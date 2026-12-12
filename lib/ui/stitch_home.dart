import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game/puzzle_catalog.dart';

const _surface = Color(0xFF181B20);
const _panel = Color(0xFF1E2228);
const _strip = Color(0xFF232830);
const _raised = Color(0xFF2B313B);
const _line = Color(0xFF323844);
const _ink = Color(0xFFEAE7DF);
const _muted = Color(0xFFA6ABB4);
const _mint = Color(0xFF6FD0A8);
const _darkInk = Color(0xFF111B16);
const _mintPanel = Color(0xFF1F3B2F);
const _amber = Color(0xFFE6BD72);

const _display = TextStyle(
  fontFamily: 'Unbounded',
  fontSize: 32,
  fontWeight: FontWeight.w800,
  height: 36 / 32,
  letterSpacing: -0.5,
  color: _ink,
);
const _brand = TextStyle(
  fontFamily: 'Unbounded',
  fontSize: 15,
  fontWeight: FontWeight.w600,
  height: 20 / 15,
  color: _ink,
);
const _headline = TextStyle(
  fontFamily: 'Noto Sans KR',
  fontSize: 18,
  fontWeight: FontWeight.w700,
  height: 24 / 18,
  letterSpacing: -0.2,
  color: _ink,
);
const _body = TextStyle(
  fontFamily: 'Noto Sans KR',
  fontSize: 14,
  height: 20 / 14,
  color: _muted,
);
const _label = TextStyle(
  fontFamily: 'Noto Sans KR',
  fontSize: 13,
  fontWeight: FontWeight.w600,
  height: 18 / 13,
);
const _mono = TextStyle(
  fontFamily: 'JetBrains Mono',
  fontSize: 12,
  fontWeight: FontWeight.w500,
  height: 16 / 12,
  letterSpacing: 0.2,
  color: _muted,
);

class StitchEntryScreen extends StatelessWidget {
  const StitchEntryScreen({super.key, required this.version});

  final String version;

  @override
  Widget build(BuildContext context) {
    return _Page(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: Text(
                      version.startsWith('v') ? version : 'v$version',
                      style: _mono.copyWith(color: _mint),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Column(
                      children: [
                        _EntryEmblem(),
                        SizedBox(height: 24),
                        Text(
                          'Cellbirch Sudoku',
                          style: _display,
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 4),
                        Text('Calm logic, anywhere.', style: _body),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryEmblem extends StatelessWidget {
  const _EntryEmblem();

  @override
  Widget build(BuildContext context) {
    const digits = ['5', '3', '4', '6', '7', '2', '1', '9', '8'];
    return ExcludeSemantics(
      child: _Corners(
        length: 12,
        child: _Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                for (var row = 0; row < 3; row++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 4,
                    children: [
                      for (final digit in digits.skip(row * 3).take(3))
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: switch (digit) {
                              '4' => _mint,
                              '7' => _mintPanel,
                              _ => _raised,
                            },
                            border: digit == '4'
                                ? null
                                : Border.all(
                                    color: digit == '7' ? _mint : _line,
                                  ),
                          ),
                          child: Text(
                            digit,
                            style: _brand.copyWith(
                              color: switch (digit) {
                                '4' => _darkInk,
                                '7' => _mint,
                                _ => _ink,
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StitchHomeScreen extends StatefulWidget {
  const StitchHomeScreen({
    super.key,
    required this.canContinue,
    required this.currentLevel,
    required this.currentTime,
    required this.currentFill,
    required this.completedDays,
    required this.currentDaily,
    required this.onContinue,
    required this.onPlay,
    required this.onDaily,
    required this.onStats,
    required this.onSettings,
  });

  final bool canContinue;
  final String currentLevel;
  final String currentTime;
  final int currentFill;
  final Map<DateTime, String> completedDays;
  final DateTime? currentDaily;
  final VoidCallback onContinue;
  final ValueChanged<SudokuDifficulty> onPlay;
  final ValueChanged<DateTime> onDaily;
  final VoidCallback onStats;
  final VoidCallback onSettings;

  @override
  State<StitchHomeScreen> createState() => _StitchHomeScreenState();
}

Future<bool?> showStitchDiscardDialog(
  BuildContext context, {
  required String currentLevel,
  required bool updated,
  Offset? anchorPoint,
}) => showDialog<bool>(
  context: context,
  anchorPoint: anchorPoint,
  barrierColor: const Color(0xD9181B20),
  builder: (dialogContext) => Dialog(
    insetPadding: const EdgeInsets.all(16),
    shape: const RoundedRectangleBorder(),
    backgroundColor: _panel,
    elevation: 0,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 384),
      child: _Card(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _CardHeader(Icons.warning_amber, 'GAME IN PROGRESS'),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  const Text('Start a new game?', style: _headline),
                  Text(
                    updated
                        ? 'Your progress changed. Your current $currentLevel game will be replaced.'
                        : 'Your current $currentLevel game will be replaced.',
                    style: _body,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: _Action(
                      label: 'Cancel',
                      primary: false,
                      onTap: () => Navigator.pop(dialogContext),
                    ),
                  ),
                  Expanded(
                    child: _Action(
                      label: 'Start New',
                      onTap: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

class _StitchHomeScreenState extends State<StitchHomeScreen> {
  SudokuDifficulty _difficulty = SudokuDifficulty.medium;
  late DateTime _selectedDate;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(DateTime.now());
    final current = widget.currentDaily;
    final candidate = current == null ? today : DateUtils.dateOnly(current);
    _selectedDate = candidate.isAfter(today) ? today : candidate;
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      setState(() {
        if (_selectedDate == today && widget.currentDaily == null) {
          _selectedDate = DateUtils.dateOnly(DateTime.now());
        }
      });
      _scheduleMidnight();
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  void _play() => widget.onPlay(_difficulty);

  @override
  Widget build(BuildContext context) {
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              spacing: 8,
              children: [
                Image.asset(
                  'assets/cellbirch_icon.png',
                  width: 34,
                  height: 34,
                  excludeFromSemantics: true,
                ),
                Expanded(
                  child: Text(
                    'Cellbirch Sudoku',
                    style: _brand.copyWith(
                      fontSize: 18,
                      height: 22 / 18,
                      letterSpacing: -0.375,
                    ),
                  ),
                ),
                Row(
                  spacing: 4,
                  children: [
                    _IconAction(Icons.bar_chart, 'Stats', widget.onStats),
                    _IconAction(
                      Icons.settings_outlined,
                      'Settings',
                      widget.onSettings,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                spacing: 12,
                children: [
                  if (widget.canContinue) _continueCard(),
                  _newGameCard(),
                  _calendarCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _continueCard() => _Corners(
    length: 10,
    child: _Card(
      child: Column(
        children: [
          const _CardHeader(Icons.timelapse, 'IN PROGRESS'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Semantics(
                    value:
                        '${widget.currentTime}, ${widget.currentFill} of 81 cells filled',
                    child: Text(widget.currentLevel, style: _headline),
                  ),
                ),
                _Action(
                  label: 'Continue',
                  playIcon: true,
                  width: 128,
                  onTap: widget.onContinue,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _newGameCard() => _Card(
    child: Column(
      children: [
        const _CardHeader(Icons.add_circle_outline, 'NEW GAME'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final selector = _difficultySelector();
              if (constraints.maxWidth < 306 ||
                  MediaQuery.textScalerOf(context).scale(13) > 16) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    selector,
                    _Action(
                      key: const ValueKey('new-game-play'),
                      label: 'Play',
                      playIcon: true,
                      onTap: _play,
                    ),
                  ],
                );
              }
              return Row(
                spacing: 12,
                children: [
                  Expanded(child: selector),
                  _Action(
                    key: const ValueKey('new-game-play'),
                    label: 'Play',
                    playIcon: true,
                    width: 128,
                    onTap: _play,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _difficultySelector() => Semantics(
    label: 'Select Difficulty',
    explicitChildNodes: true,
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(
        children: [
          for (final (difficulty, label) in const [
            (SudokuDifficulty.easy, 'Easy'),
            (SudokuDifficulty.medium, 'Normal'),
            (SudokuDifficulty.hard, 'Hard'),
          ]) ...[
            if (difficulty != SudokuDifficulty.easy)
              const ColoredBox(
                color: _line,
                child: SizedBox(width: 1, height: 34),
              ),
            Expanded(
              child: Semantics(
                button: true,
                selected: _difficulty == difficulty,
                child: Material(
                  color: _difficulty == difficulty ? _mintPanel : _panel,
                  child: InkWell(
                    onTap: () => setState(() => _difficulty = difficulty),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: _label.copyWith(
                          color: _difficulty == difficulty ? _mint : _muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  void _moveMonth(int direction, DateTime today) {
    final first = DateTime(_selectedDate.year, _selectedDate.month + direction);
    final last = DateTime(first.year, first.month + 1, 0);
    setState(() {
      _selectedDate = DateUtils.isSameMonth(first, today)
          ? today
          : direction < 0
          ? last
          : first;
    });
  }

  Widget _calendarCard() {
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final today = DateUtils.dateOnly(DateTime.now());
    final month = DateTime(_selectedDate.year, _selectedDate.month);
    final offset = month.weekday - DateTime.monday;
    final dayCount = DateUtils.getDaysInMonth(month.year, month.month);
    final completed = widget.completedDays;
    final current = widget.currentDaily;
    final activeDay = current == null ? null : DateUtils.dateOnly(current);
    final inProgress = activeDay == _selectedDate;
    final showJump =
        activeDay != null &&
        !inProgress &&
        !activeDay.isAfter(today) &&
        (activeDay.isBefore(today) || !DateUtils.isSameMonth(activeDay, month));
    final clearTime = completed[_selectedDate];
    final solved = clearTime != null;
    final isToday = DateUtils.isSameDay(_selectedDate, today);
    final dayLabel = _selectedDate.day.toString().padLeft(2, '0');
    final dateStatus = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text('${months[month.month - 1]} $dayLabel', style: _headline),
        _CardLabel(
          inProgress
              ? Icons.timelapse
              : solved
              ? Icons.check_circle_outline
              : Icons.today_outlined,
          inProgress
              ? 'IN PROGRESS'
              : solved
              ? 'SOLVED · $clearTime'
              : isToday
              ? 'TODAY'
              : 'UNSOLVED',
        ),
      ],
    );
    final action = _Action(
      key: const ValueKey('daily-action'),
      label: inProgress
          ? 'Continue'
          : solved
          ? 'Replay'
          : 'Play',
      playIcon: true,
      onTap: () => widget.onDaily(_selectedDate),
    );

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            Icons.today_outlined,
            'DAILY',
            trailing: Row(
              spacing: 4,
              children: [
                _IconAction(
                  Icons.chevron_left,
                  'Previous month',
                  () => _moveMonth(-1, today),
                  size: 28,
                ),
                Text(
                  '${month.year}.${month.month.toString().padLeft(2, '0')}',
                  style: _mono.copyWith(color: _ink),
                ),
                _IconAction(
                  Icons.chevron_right,
                  'Next month',
                  DateUtils.isSameMonth(month, today)
                      ? null
                      : () => _moveMonth(1, today),
                  size: 28,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              spacing: 4,
              children: [
                Row(
                  spacing: 4,
                  children: [
                    for (final weekday in const [
                      'M',
                      'T',
                      'W',
                      'T',
                      'F',
                      'S',
                      'S',
                    ])
                      Expanded(
                        child: Text(
                          weekday,
                          textAlign: TextAlign.center,
                          style: _mono,
                        ),
                      ),
                  ],
                ),
                for (var week = 0; week * 7 < offset + dayCount; week++)
                  Row(
                    spacing: 4,
                    children: [
                      for (var column = 0; column < 7; column++)
                        Expanded(
                          child: _calendarDay(
                            month,
                            week * 7 + column - offset + 1,
                            dayCount,
                            today,
                            completed,
                            activeDay,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (MediaQuery.textScalerOf(context).scale(13) > 16)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [dateStatus, action],
                  )
                else
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(child: dateStatus),
                      SizedBox(width: 128, child: action),
                    ],
                  ),
                if (showJump)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const ValueKey('daily-jump'),
                      onPressed: () =>
                          setState(() => _selectedDate = activeDay),
                      child: Text(
                        'Go to unfinished daily puzzle',
                        textAlign: TextAlign.center,
                        style: _label.copyWith(color: _mint),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarDay(
    DateTime month,
    int day,
    int dayCount,
    DateTime today,
    Map<DateTime, String> completed,
    DateTime? activeDay,
  ) {
    if (day < 1 || day > dayCount) return const SizedBox.shrink();
    final date = DateTime(month.year, month.month, day);
    final inProgress = date == activeDay;
    final solved = !inProgress && completed.containsKey(date);
    final isToday = date == today;
    final future = date.isAfter(today);
    final selected = date == _selectedDate;
    final fill = inProgress
        ? _raised
        : solved
        ? _mint
        : isToday
        ? _mintPanel
        : future
        ? _strip
        : _raised;
    final ink = inProgress
        ? _amber
        : solved
        ? _darkInk
        : isToday
        ? _mint
        : future
        ? _muted
        : _ink;
    final border = selected || isToday || inProgress
        ? Border.all(
            color: inProgress
                ? _amber
                : solved
                ? _ink
                : _mint,
            width: selected && (isToday || solved || inProgress) ? 2 : 1,
          )
        : null;

    return Semantics(
      button: true,
      selected: selected,
      enabled: !future,
      label: MaterialLocalizations.of(context).formatFullDate(date),
      value: inProgress ? 'In progress' : null,
      child: Material(
        color: fill,
        child: InkWell(
          onTap: future ? null : () => setState(() => _selectedDate = date),
          child: SizedBox(
            height: 40,
            child: Ink(
              decoration: BoxDecoration(border: border),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$day',
                        textAlign: TextAlign.center,
                        style: _mono.copyWith(color: ink),
                        semanticsLabel: '',
                      ),
                    ),
                  ),
                  if (inProgress)
                    const Positioned(
                      bottom: 2,
                      child: ColoredBox(
                        color: _amber,
                        child: SizedBox(width: 10, height: 2),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: _surface,
    child: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 448),
          child: SizedBox.expand(
            child: Container(
              decoration: const BoxDecoration(
                border: Border.symmetric(vertical: BorderSide(color: _line)),
              ),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: _panel,
      border: Border.all(color: _line),
    ),
    child: child,
  );
}

class _CardHeader extends StatelessWidget {
  const _CardHeader(this.icon, this.label, {this.trailing});

  final IconData icon;
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: 12,
      vertical: trailing == null ? 8 : 4,
    ),
    decoration: const BoxDecoration(
      color: _strip,
      border: Border(bottom: BorderSide(color: _line)),
    ),
    child: Row(
      children: [
        Expanded(child: _CardLabel(icon, label)),
        if (trailing case final controls?) controls,
      ],
    ),
  );
}

class _CardLabel extends StatelessWidget {
  const _CardLabel(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 4,
    children: [
      Icon(icon, color: _mint, size: 14),
      Flexible(child: Text(label, style: _mono)),
    ],
  );
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.label,
    required this.onTap,
    this.playIcon = false,
    this.primary = true,
    this.width,
  });

  final String label;
  final VoidCallback onTap;
  final bool playIcon;
  final bool primary;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final color = primary ? _darkInk : _ink;
    return SizedBox(
      width: width,
      child: Material(
        color: primary ? _mint : _strip,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
          side: BorderSide(color: primary ? _mint : _line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 4,
                children: [
                  if (playIcon) Icon(Icons.play_arrow, color: color, size: 20),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: _label.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction(this.icon, this.label, this.onTap, {this.size = 36});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: IconButton(
      onPressed: onTap,
      tooltip: label,
      padding: EdgeInsets.zero,
      color: size == 36 ? _ink : _muted,
      disabledColor: _muted.withValues(alpha: 0.45),
      iconSize: size == 36 ? 20 : 16,
      icon: Icon(icon),
    ),
  );
}

class _Corners extends StatelessWidget {
  const _Corners({required this.length, required this.child});

  final double length;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      for (final top in [true, false])
        for (final left in [true, false])
          Positioned(
            top: top ? -4 : null,
            bottom: top ? null : -4,
            left: left ? -4 : null,
            right: left ? null : -4,
            width: length,
            height: length,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: top
                        ? const BorderSide(color: _mint, width: 2)
                        : BorderSide.none,
                    bottom: top
                        ? BorderSide.none
                        : const BorderSide(color: _mint, width: 2),
                    left: left
                        ? const BorderSide(color: _mint, width: 2)
                        : BorderSide.none,
                    right: left
                        ? BorderSide.none
                        : const BorderSide(color: _mint, width: 2),
                  ),
                ),
              ),
            ),
          ),
    ],
  );
}
