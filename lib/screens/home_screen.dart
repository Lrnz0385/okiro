import 'dart:async';
import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import '../database_helper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<int> _frameAnimation;
  late PageController _pageController;
  int _currentPage = 0;

  List<Map<String, dynamic>> _alarms = [];
  bool _isSettingUp = false;
  int? _editingAlarmId;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _hourController = TextEditingController();
  final TextEditingController _minuteController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();
  final TextEditingController _musicController = TextEditingController();

  final TextEditingController _globalHourController = TextEditingController();
  final TextEditingController _globalMinuteController = TextEditingController();

  final FocusNode _alarmHourFocusNode = FocusNode();
  final FocusNode _alarmMinuteFocusNode = FocusNode();
  final FocusNode _globalHourFocusNode = FocusNode();
  final FocusNode _globalMinuteFocusNode = FocusNode();

  final DatabaseHelper _dbHelper = DatabaseHelper();
  final int _currentUserId = 1;
  Timer? _clockTimer;
  bool _isAlarmTriggered = false;
  String? _triggeredAlarmName;
  Timer? _alarmDurationTimer;
  String? _lastPlayedAlarmName;
  String? _lastPlayedMusicPath;

  final AudioPlayer _audioPlayer = AudioPlayer();
  final List<String> _availableSounds = [
    'bbno\$ - two official music video.mp3',
  ];

  Future<void> _pickCustomMusic() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        String filePath = result.files.single.path!;
        setState(() {
          if (!_availableSounds.contains(filePath)) {
            _availableSounds.add(filePath);
          }
          _musicController.text = filePath;
        });
      }
    } catch (e) {
      _showError('Error picking file: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _initTime();
    _startClock();
    _loadAlarms();

    _pageController = PageController();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    )..repeat();

    _frameAnimation = IntTween(begin: 1, end: 38).animate(_animationController);

    // Forward Auto-focus listeners
    _hourController.addListener(() {
      if (_hourController.text.length == 2) {
        _alarmMinuteFocusNode.requestFocus();
      }
    });
    _globalHourController.addListener(() {
      if (_globalHourController.text.length == 2) {
        _globalMinuteFocusNode.requestFocus();
      }
    });

    // Backward Auto-focus listeners (on delete)
    _minuteController.addListener(() {
      if (_minuteController.text.isEmpty && _alarmMinuteFocusNode.hasFocus) {
        _alarmHourFocusNode.requestFocus();
      }
    });
    _globalMinuteController.addListener(() {
      if (_globalMinuteController.text.isEmpty && _globalMinuteFocusNode.hasFocus) {
        _globalHourFocusNode.requestFocus();
      }
    });

    // Add global keyboard handler
    HardwareKeyboard.instance.addHandler(_handleGlobalKeys);
  }

  bool _handleGlobalKeys(KeyEvent event) {
    if (event is KeyDownEvent) {
      final isAltPressed = HardwareKeyboard.instance.isAltPressed;

      // TRIGGER ALARM (Alt + S)
      if (isAltPressed && event.logicalKey == LogicalKeyboardKey.keyS) {
        // Use the last played info, or fallback to the first alarm in the list, 
        // or a default sound if nothing exists yet.
        String nameToPlay = _lastPlayedAlarmName ?? 
                           (_alarms.isNotEmpty ? _alarms.first['name'] : "Manual Alarm");
        
        String? musicToPlay = _lastPlayedMusicPath ?? 
                             (_alarms.isNotEmpty ? _alarms.first['musicPath'] : _availableSounds.first);

        _triggerAlarm(nameToPlay, 5, musicToPlay);
        return true; 
      }

      // DISMISS ALARM (Alt + X)
      if (isAltPressed && event.logicalKey == LogicalKeyboardKey.keyX) {
        _dismissAlarm();
        return true; 
      }
    }
    return false;
  }

  void _initTime() {
    _globalHourController.text = '01';
    _globalMinuteController.text = '00';
  }

  void _startClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      _updateClock();
      _checkAlarms();
    });
  }

  void _updateClock() {
    int currentHour = int.tryParse(_globalHourController.text) ?? 1;
    int currentMinute = int.tryParse(_globalMinuteController.text) ?? 0;

    currentMinute++;
    if (currentMinute >= 60) {
      currentMinute = 0;
      currentHour++;
      if (currentHour > 24) {
        currentHour = 1;
      }
    }

    setState(() {
      _globalHourController.text = currentHour.toString().padLeft(2, '0');
      _globalMinuteController.text = currentMinute.toString().padLeft(2, '0');
    });
  }

  void _checkAlarms() {
    if (_isAlarmTriggered) return;

    final String currentHourStr = _globalHourController.text;
    final String currentMinuteStr = _globalMinuteController.text;

    for (var alarm in _alarms) {
      final String alarmHourStr = alarm['hour'].toString().padLeft(2, '0');
      final String alarmMinuteStr = alarm['minute'].toString().padLeft(2, '0');

      if (currentHourStr == alarmHourStr && currentMinuteStr == alarmMinuteStr) {
        _triggerAlarm(alarm['name'], alarm['duration'] ?? 1, alarm['musicPath']);
        break;
      }
    }
  }

  void _triggerAlarm(String name, int durationMinutes, String? musicPath) {
    _alarmDurationTimer?.cancel();
    
    setState(() {
      _isAlarmTriggered = true;
      _triggeredAlarmName = name;
      // Store these for the global key shortcut
      _lastPlayedAlarmName = name;
      _lastPlayedMusicPath = musicPath;
    });

    if (musicPath != null && musicPath.isNotEmpty) {
      if (File(musicPath).existsSync()) {
        _audioPlayer.play(DeviceFileSource(musicPath));
      } else {
        _audioPlayer.play(AssetSource('sounds/$musicPath'));
      }
    }

    _alarmDurationTimer = Timer(Duration(seconds: durationMinutes), () {
      if (mounted && _isAlarmTriggered) {
        _dismissAlarm();
      }
    });
  }

  void _dismissAlarm() {
    _alarmDurationTimer?.cancel();
    _audioPlayer.stop();
    setState(() {
      _isAlarmTriggered = false;
      _triggeredAlarmName = null;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Pre-cache all frames to prevent flickering
    for (int i = 1; i <= 38; i++) {
      precacheImage(AssetImage('assets/images/home_animation/$i.png'), context);
    }
  }

  Future<void> _loadAlarms() async {
    final alarms = await _dbHelper.getAlarms(_currentUserId);
    setState(() {
      _alarms = alarms;

      // Ensure any custom music paths in the DB are added to _availableSounds
      for (var alarm in alarms) {
        String? musicPath = alarm['musicPath'];
        if (musicPath != null && musicPath.isNotEmpty) {
          if (File(musicPath).existsSync() && !_availableSounds.contains(musicPath)) {
            _availableSounds.add(musicPath);
          }
        }
      }

      // If we just loaded alarms and there are some, but we were on a page that no longer exists
      if (_currentPage >= (_alarms.isEmpty ? 1 : _alarms.length) && _currentPage > 0) {
        _currentPage = 0;
        _pageController.jumpToPage(0);
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeys);
    _clockTimer?.cancel();
    _alarmDurationTimer?.cancel();
    _animationController.dispose();
    _pageController.dispose();
    _nameController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    _durationController.dispose();
    _musicController.dispose();
    _globalHourController.dispose();
    _globalMinuteController.dispose();
    _alarmHourFocusNode.dispose();
    _alarmMinuteFocusNode.dispose();
    _globalHourFocusNode.dispose();
    _globalMinuteFocusNode.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset('assets/images/logo.png', height: 40),
                    const SizedBox(width: 10),
                    Text(
                      'Okiro',
                      style: GoogleFonts.pixelifySans(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Global Time - Now Inline and Editable
              Padding(
                padding: const EdgeInsets.only(right: 40.0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildInlineTimeField(_globalHourController, _globalHourFocusNode),
                      Text(
                        ' : ',
                        style: GoogleFonts.dotGothic16(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white70,
                        ),
                      ),
                      _buildInlineTimeField(_globalMinuteController, _globalMinuteFocusNode),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _buildMainDisplay(),
              const SizedBox(height: 40),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40.0),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (!_isSettingUp) {
                        setState(() {
                          _isSettingUp = true;
                          _editingAlarmId = null;
                        });
                      } else {
                        _saveAlarm();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3F51B5),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(color: Colors.white, width: 2),
                      ),
                    ),
                    child: Text(
                      _isSettingUp
                          ? (_editingAlarmId != null ? 'Update Alarm' : 'Set Alarm')
                          : 'Create',
                      style: GoogleFonts.dotGothic16(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              if (_isSettingUp) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _isSettingUp = false;
                      _editingAlarmId = null;
                      _nameController.clear();
                      _hourController.clear();
                      _minuteController.clear();
                      _durationController.clear();
                      _musicController.clear();
                    });
                  },
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.dotGothic16(color: Colors.white70),
                  ),
                ),
              ],
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInlineTimeField(TextEditingController controller, FocusNode focusNode) {
    return SizedBox(
      width: 35,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 2,
        cursorColor: Colors.white70,
        style: GoogleFonts.dotGothic16(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.white70,
        ),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          counterText: '',
        ),
      ),
    );
  }

  Widget _buildMainDisplay() {
    int pageCount = _alarms.isEmpty ? 1 : _alarms.length;

    return Column(
      children: [
        // Animation Portal
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 40),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
              aspectRatio: 1 / 1,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _frameAnimation,
                    builder: (context, child) {
                      return Image.asset(
                        'assets/images/home_animation/${_frameAnimation.value}.png',
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                      );
                    },
                  ),
                  if (_isSettingUp)
                    _buildSetupOverlay()
                  else
                    ScrollConfiguration(
                      behavior: const ScrollBehavior().copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                        },
                      ),
                      child: PageView(
                        controller: _pageController,
                        onPageChanged: (index) {
                          setState(() {
                            _currentPage = index;
                          });
                        },
                        children: _alarms.isEmpty
                            ? [_buildInitialViewInsidePortal()]
                            : _alarms.map((alarm) => _buildActiveAlarmOverlay(alarm)).toList(),
                      ),
                    ),
                  if (_isAlarmTriggered)
                    _buildAlarmTriggeredOverlay(),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Dynamic Dotted Indicator
        if (pageCount > 1 && !_isSettingUp) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(pageCount, (index) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _currentPage == index ? Colors.white : Colors.white.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildInitialViewInsidePortal() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '-- : --',
            style: GoogleFonts.dotGothic16(
              fontSize: 60,
              fontWeight: FontWeight.bold,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveAlarmOverlay(Map<String, dynamic> alarm) {
    final String hour = alarm['hour'].toString().padLeft(2, '0');
    final String minute = alarm['minute'].toString().padLeft(2, '0');

    return Stack(
      children: [
        // Name at top left of Animation Portal - Now clickable
        Positioned(
          top: 15,
          left: 15,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _isSettingUp = true;
                _editingAlarmId = alarm['id'];
                _nameController.text = alarm['name'];
                _hourController.text = alarm['hour'].toString().padLeft(2, '0');
                _minuteController.text = alarm['minute'].toString().padLeft(2, '0');
                _durationController.text = alarm['duration'].toString();
                _musicController.text = alarm['musicPath'] ?? '';
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.edit, color: Colors.white70, size: 12),
                  const SizedBox(width: 4),
                  Text(
                    alarm['name'],
                    style: GoogleFonts.dotGothic16(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  
                ],
              ),
            ),
          ),
        ),
        // Alarm time at middle (Military format, white text, no background)
        Center(
          child: Text(
            '$hour : $minute',
            style: GoogleFonts.dotGothic16(
              fontSize: 64,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [
                Shadow(
                  blurRadius: 10.0,
                  color: Colors.black.withValues(alpha: 0.5),
                  offset: const Offset(2.0, 2.0),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAlarmTriggeredOverlay() {
    return Container(
      color: Colors.red.withValues(alpha: 0.8),
      width: double.infinity,
      height: double.infinity,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.alarm_on, color: Colors.white, size: 80),
          const SizedBox(height: 20),
          Text(
            'ALARM!',
            style: GoogleFonts.dotGothic16(
              fontSize: 40,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            _triggeredAlarmName ?? '',
            style: GoogleFonts.dotGothic16(
              fontSize: 24,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetupOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      child: Stack(
        children: [
          if (_editingAlarmId != null)
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 28),
                onPressed: () async {
                  await _dbHelper.deleteAlarm(_editingAlarmId!);
                  if (!mounted) return;
                  setState(() {
                    _isSettingUp = false;
                    _editingAlarmId = null;
                  });
                  _loadAlarms();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Alarm deleted')),
                  );
                },
              ),
            ),
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildOverlayButton('Alarm Name', _nameController, Icons.edit_note),
              Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildTimeField(_hourController, '00', _alarmHourFocusNode),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          ':',
                          style: GoogleFonts.dotGothic16(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      _buildTimeField(_minuteController, '00', _alarmMinuteFocusNode, isMinute: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildDurationRow(),
                ],
              ),
              _buildMusicSelector(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDurationRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Duration : ',
          style: GoogleFonts.dotGothic16(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        Container(
          width: 50,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24, width: 1),
          ),
          child: TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: GoogleFonts.dotGothic16(fontSize: 16, color: Colors.white),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMusicSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.music_note, color: Colors.white70, size: 20),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                alignment: Alignment.center,
                value: _musicController.text.isEmpty ? null : _musicController.text,
                hint: Center(child: Text('Alarm Music', style: GoogleFonts.dotGothic16(color: Colors.white38, fontSize: 16))),
                dropdownColor: Colors.black87,
                style: GoogleFonts.dotGothic16(fontSize: 16, color: Colors.white),
                selectedItemBuilder: (BuildContext context) {
                  List<String> allItems = ['SELECT_MUSIC_PLACEHOLDER', ..._availableSounds];
                  return allItems.map<Widget>((String item) {
                    if (item == 'SELECT_MUSIC_PLACEHOLDER') {
                      return Center(child: Text('Select music...', style: GoogleFonts.dotGothic16(fontSize: 16, color: Colors.white)));
                    }
                    String displayName = File(item).existsSync() ? p.basename(item) : item;
                    return Center(
                      child: Text(
                        displayName,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dotGothic16(fontSize: 16, color: Colors.white),
                      ),
                    );
                  }).toList();
                },
                items: [
                  DropdownMenuItem<String>(
                    value: 'SELECT_MUSIC_PLACEHOLDER',
                    child: Row(
                      children: [
                        const Icon(Icons.folder_open, color: Colors.white70, size: 18),
                        const SizedBox(width: 8),
                        Text('Select music...', style: GoogleFonts.dotGothic16()),
                      ],
                    ),
                  ),
                  ..._availableSounds.map((String sound) {
                    String displayName = File(sound).existsSync() ? p.basename(sound) : sound;
                    return DropdownMenuItem<String>(
                      value: sound,
                      child: Text(
                        displayName,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    );
                  }),
                ],
                onChanged: (String? newValue) {
                  if (newValue == 'SELECT_MUSIC_PLACEHOLDER') {
                    _pickCustomMusic();
                  } else {
                    setState(() {
                      _musicController.text = newValue ?? '';
                    });
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayButton(String label, TextEditingController controller, IconData icon, {bool isNumeric = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white24, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: TextField(
              controller: controller,
              keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
              style: GoogleFonts.dotGothic16(fontSize: 16, color: Colors.white),
              decoration: InputDecoration(
                hintText: label,
                hintStyle: GoogleFonts.dotGothic16(color: Colors.white38, fontSize: 16),
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeField(TextEditingController controller, String hint, FocusNode focusNode, {bool isMinute = false}) {
    return Container(
      width: 70,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 2,
        style: GoogleFonts.dotGothic16(
          fontSize: 40,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.dotGothic16(color: Colors.white24),
          counterText: '',
          border: InputBorder.none,
          isDense: true,
        ),
      ),
    );
  }

  Future<void> _saveAlarm() async {
    final String name = _nameController.text.trim().isEmpty ? "My Alarm" : _nameController.text;
    final int? hours = int.tryParse(_hourController.text);
    final int? minutes = int.tryParse(_minuteController.text);
    final int? duration = int.tryParse(_durationController.text);
    final String musicPath = _musicController.text;

    if (hours == null || hours < 1 || hours > 24) {
      _showError('Please enter a valid hour (01-24)');
      return;
    }

    if (minutes == null || minutes < 0 || minutes > 59) {
      _showError('Please enter valid minutes (0-59)');
      return;
    }

    if (duration == null || duration <= 0) {
      _showError('Please enter a valid duration');
      return;
    }

    final alarmData = {
      'name': name,
      'hour': hours,
      'minute': minutes,
      'duration': duration,
      'musicPath': musicPath,
    };

    if (_editingAlarmId != null) {
      await _dbHelper.updateAlarm(_editingAlarmId!, alarmData);
    } else {
      await _dbHelper.insertAlarm(_currentUserId, alarmData);
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.green,
        content: Text(
          _editingAlarmId != null ? 'Alarm updated!' : 'Alarm set!',
          style: GoogleFonts.dotGothic16(color: Colors.white),
        ),
        duration: const Duration(seconds: 3),
      ),
    );

    setState(() {
      _isSettingUp = false;
      _editingAlarmId = null;
      _nameController.clear();
      _hourController.clear();
      _minuteController.clear();
      _durationController.clear();
      _musicController.clear();
    });
    _loadAlarms();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.redAccent,
        content: Text(
          message,
          style: GoogleFonts.dotGothic16(color: Colors.white),
        ),
      ),
    );
  }
}
