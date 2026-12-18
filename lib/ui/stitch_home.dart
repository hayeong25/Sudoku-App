import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../game/puzzle_catalog.dart';
import 'sudoku_dialogs.dart';
import 'sudoku_viewport.dart';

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

  final String? version;

  @override
  Widget build(BuildContext context) {
    final version = this.version;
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
                  if (version != null)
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
                        FittedBox(fit: BoxFit.scaleDown, child: _EntryEmblem()),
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
    this.now = DateTime.now,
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
  final DateTime Function() now;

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
        child: SingleChildScrollView(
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
                        minHeight: kMinInteractiveDimension,
                        primary: false,
                        onTap: () => Navigator.pop(dialogContext),
                      ),
                    ),
                    Expanded(
                      child: _Action(
                        label: 'Start New',
                        minHeight: kMinInteractiveDimension,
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
  ),
);

class _StitchHomeScreenState extends State<StitchHomeScreen> {
  SudokuDifficulty _difficulty = SudokuDifficulty.medium;
  late DateTime _selectedDate;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    final today = DateUtils.dateOnly(widget.now());
    final current = widget.currentDaily;
    final candidate = current == null ? today : DateUtils.dateOnly(current);
    _selectedDate = candidate.isAfter(today) ? today : candidate;
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    final now = widget.now();
    final today = DateUtils.dateOnly(now);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      setState(() {
        if (_selectedDate == today && widget.currentDaily == null) {
          _selectedDate = DateUtils.dateOnly(widget.now());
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

  void _playDaily() {
    final today = DateUtils.dateOnly(widget.now());
    if (_selectedDate.isAfter(today)) {
      setState(() => _selectedDate = today);
      _midnight?.cancel();
      _scheduleMidnight();
      return;
    }
    widget.onDaily(_selectedDate);
  }

  Future<void> _chooseDailyDate() async {
    var month = DateTime(_selectedDate.year, _selectedDate.month);
    final date = await showDialog<DateTime>(
      context: context,
      anchorPoint: sudokuDialogAnchor(
        Navigator.of(context, rootNavigator: true).context,
      ),
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final today = DateUtils.dateOnly(widget.now());
          final latestMonth = DateTime(today.year, today.month);
          final shown = month.isAfter(latestMonth) ? latestMonth : month;
          final isCurrentMonth = shown == latestMonth;
          final lastDay = isCurrentMonth
              ? today.day
              : DateUtils.getDaysInMonth(shown.year, shown.month);
          final localizations = MaterialLocalizations.of(context);
          return SudokuChoiceDialog(
            key: ValueKey(shown),
            title: 'Play a daily puzzle',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Text(
                  localizations.formatMonthYear(shown),
                  textAlign: TextAlign.center,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    _IconAction(
                      Icons.chevron_left,
                      'Previous month',
                      () => setDialogState(
                        () => month = DateTime(shown.year, shown.month - 1),
                      ),
                    ),
                    _IconAction(
                      Icons.chevron_right,
                      'Next month',
                      isCurrentMonth
                          ? null
                          : () => setDialogState(
                              () =>
                                  month = DateTime(shown.year, shown.month + 1),
                            ),
                    ),
                  ],
                ),
                for (var day = lastDay; day >= 1; day--)
                  _dailyDateChoice(
                    dialogContext,
                    DateTime(shown.year, shown.month, day),
                    today,
                  ),
              ],
            ),
          );
        },
      ),
    );
    if (date != null && mounted) {
      setState(() => _selectedDate = date);
      _playDaily();
    }
  }

  Widget _dailyDateChoice(BuildContext context, DateTime date, DateTime today) {
    final inProgress = DateUtils.isSameDay(date, widget.currentDaily);
    final status = _dailyStatus(
      date == today,
      inProgress,
      widget.completedDays[date],
    );
    return Semantics(
      selected: date == _selectedDate,
      child: TextButton(
        style: sudokuChoiceButtonStyle,
        onPressed: () => Navigator.pop(context, date),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(MaterialLocalizations.of(context).formatFullDate(date)),
            if (status != null) Text(status),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final month = DateTime(_selectedDate.year, _selectedDate.month);
    final dayCount = DateUtils.getDaysInMonth(month.year, month.month);
    final sixWeeks = month.weekday - DateTime.monday + dayCount > 35;
    final compactCards = sixWeeks && widget.canContinue;
    const logoWidth = 34.0;
    final logo = Image.asset(
      'assets/cellbirch_icon.png',
      width: logoWidth,
      height: logoWidth,
      excludeFromSemantics: true,
    );
    final titleStyle = _brand.copyWith(
      fontSize: 18,
      height: 22 / 18,
      letterSpacing: -0.375,
    );
    final showDateChooser =
        Theme.of(context).platform == TargetPlatform.android;
    final actions = Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        if (showDateChooser)
          _IconAction(
            Icons.calendar_month_outlined,
            'Choose daily date',
            _chooseDailyDate,
          ),
        _IconAction(Icons.bar_chart, 'Stats', widget.onStats),
        _IconAction(Icons.settings_outlined, 'Settings', widget.onSettings),
      ],
    );
    const title = 'Cellbirch Sudoku';
    const headerGap = 8.0;
    final wordWidth = TextPainter.computeWidth(
      text: TextSpan(text: 'Cellbirch', style: titleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final inlineWidth =
        logoWidth +
        (kMinInteractiveDimension + 4) * (showDateChooser ? 3 : 2) -
        4 +
        headerGap * 2 +
        wordWidth;
    final header = Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < inlineWidth) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  runSpacing: 4,
                  children: [logo, actions],
                ),
                FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Cellbirch\nSudoku',
                    semanticsLabel: title,
                    style: titleStyle,
                  ),
                ),
              ],
            );
          }
          return Row(
            spacing: headerGap,
            children: [
              logo,
              Expanded(child: Text(title, style: titleStyle)),
              actions,
            ],
          );
        },
      ),
    );
    Widget cards({required bool scroll}) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: sixWeeks ? 10 : 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: sixWeeks ? 8 : 12,
        children: [
          if (widget.canContinue) _continueCard(sixWeeks, scroll: scroll),
          _newGameCard(compactCards, scroll: scroll),
          _calendarCard(month, dayCount, scroll: scroll),
        ],
      ),
    );
    return _Page(
      child: LayoutBuilder(
        builder: (context, viewport) {
          if (viewport.maxHeight < 250) {
            return SingleChildScrollView(
              primary: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [header, cards(scroll: true)],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scroll =
                        constraints.maxWidth < 320 ||
                        constraints.maxHeight < 480 ||
                        MediaQuery.textScalerOf(context).scale(13) > 16;
                    final content = cards(scroll: scroll);
                    if (scroll || !widget.canContinue) {
                      return SingleChildScrollView(
                        primary: false,
                        child: content,
                      );
                    }
                    return FittedBox(
                      alignment: Alignment.topCenter,
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: content,
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _continueCard(bool sixWeeks, {required bool scroll}) {
    final level = Semantics(
      value: '${widget.currentTime}, ${widget.currentFill} of 81 cells filled',
      child: Text(widget.currentLevel, style: _headline),
    );
    final action = _Action(
      label: 'Continue',
      playIcon: true,
      width: scroll ? null : 128,
      minHeight: scroll ? kMinInteractiveDimension : 0,
      onTap: widget.onContinue,
    );
    return _Corners(
      length: 10,
      child: _Card(
        child: Column(
          children: [
            const _CardHeader(Icons.timelapse, 'IN PROGRESS'),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: sixWeeks ? 2 : 6,
              ),
              child: scroll
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [level, action],
                    )
                  : Row(
                      spacing: 12,
                      children: [
                        Expanded(child: level),
                        action,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _newGameCard(bool compact, {required bool scroll}) => _Card(
    key: const ValueKey('new-game-card'),
    child: Column(
      children: [
        const _CardHeader(Icons.add_circle_outline, 'NEW GAME'),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: compact ? 4 : 8,
          ),
          child: LayoutBuilder(
            builder: (_, constraints) {
              final selector = _difficultySelector(stacked: scroll);
              if (scroll || constraints.maxWidth < 306) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    selector,
                    _Action(
                      key: const ValueKey('new-game-play'),
                      label: 'Play',
                      playIcon: true,
                      minHeight: scroll ? kMinInteractiveDimension : 0,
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

  Widget _difficultySelector({required bool stacked}) {
    final choices = [
      for (final (difficulty, label) in const [
        (SudokuDifficulty.easy, 'Easy'),
        (SudokuDifficulty.medium, 'Normal'),
        (SudokuDifficulty.hard, 'Hard'),
      ])
        Semantics(
          button: true,
          selected: _difficulty == difficulty,
          child: Material(
            color: _difficulty == difficulty ? _mintPanel : _panel,
            child: InkWell(
              onTap: () => setState(() => _difficulty = difficulty),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: stacked ? kMinInteractiveDimension : 0,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Center(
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
        ),
    ];
    return Semantics(
      label: 'Select Difficulty',
      explicitChildNodes: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(2),
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < choices.length; index++) ...[
                    if (index > 0)
                      const ColoredBox(
                        color: _line,
                        child: SizedBox(height: 1),
                      ),
                    choices[index],
                  ],
                ],
              )
            : Row(
                children: [
                  for (var index = 0; index < choices.length; index++) ...[
                    if (index > 0)
                      const ColoredBox(
                        color: _line,
                        child: SizedBox(width: 1, height: 34),
                      ),
                    Expanded(child: choices[index]),
                  ],
                ],
              ),
      ),
    );
  }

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

  Widget _calendarCard(DateTime month, int dayCount, {required bool scroll}) {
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
    final today = DateUtils.dateOnly(widget.now());
    final offset = month.weekday - DateTime.monday;
    final completed = widget.completedDays;
    final current = widget.currentDaily;
    final activeDay = current == null ? null : DateUtils.dateOnly(current);
    final inProgress = activeDay == _selectedDate;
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
      minHeight: scroll ? kMinInteractiveDimension : 0,
      onTap: _playDaily,
    );
    final previousMonth = _IconAction(
      Icons.chevron_left,
      'Previous month',
      () => _moveMonth(-1, today),
      size: scroll ? kMinInteractiveDimension : 28,
      compactIcon: true,
    );
    final nextMonth = _IconAction(
      Icons.chevron_right,
      'Next month',
      DateUtils.isSameMonth(month, today) ? null : () => _moveMonth(1, today),
      size: scroll ? kMinInteractiveDimension : 28,
      compactIcon: true,
    );
    final monthLabel = Text(
      '${month.year}.${month.month.toString().padLeft(2, '0')}',
      textAlign: TextAlign.center,
      style: _mono.copyWith(color: _ink),
    );
    Widget dayTile(int day) => _calendarDay(
      month,
      day,
      dayCount,
      today,
      completed,
      activeDay,
      height: scroll ? kMinInteractiveDimension : 40,
    );

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            Icons.today_outlined,
            'DAILY',
            stackTrailing: scroll,
            trailing: scroll
                ? Column(
                    spacing: 4,
                    children: [
                      monthLabel,
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 2,
                        runSpacing: 4,
                        children: [previousMonth, nextMonth],
                      ),
                    ],
                  )
                : Row(
                    spacing: 4,
                    children: [previousMonth, monthLabel, nextMonth],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: scroll
                ? Wrap(
                    spacing: 2,
                    runSpacing: 4,
                    children: [
                      for (var day = 1; day <= dayCount; day++)
                        SizedBox(
                          width: kMinInteractiveDimension,
                          child: dayTile(day),
                        ),
                    ],
                  )
                : Column(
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
                                child: dayTile(week * 7 + column - offset + 1),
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
            child: scroll
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [dateStatus, action],
                  )
                : Row(
                    spacing: 12,
                    children: [
                      Expanded(child: dateStatus),
                      SizedBox(width: 128, child: action),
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
    DateTime? activeDay, {
    required double height,
  }) {
    if (day < 1 || day > dayCount) return const SizedBox.shrink();
    final date = DateTime(month.year, month.month, day);
    final inProgress = date == activeDay;
    final solved = !inProgress && completed.containsKey(date);
    final isToday = date == today;
    final future = date.isAfter(today);
    final selected = date == _selectedDate;
    final status = _dailyStatus(isToday, inProgress, completed[date]);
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
      value: status,
      child: Material(
        color: fill,
        child: InkWell(
          onTap: future ? null : () => setState(() => _selectedDate = date),
          child: SizedBox(
            height: height,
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

String? _dailyStatus(bool today, bool inProgress, String? completedTime) {
  final parts = [
    if (today) 'Today',
    if (inProgress)
      'In progress'
    else if (completedTime != null)
      'Solved, $completedTime',
  ];
  return parts.isEmpty ? null : parts.join(', ');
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
  const _Card({required this.child, super.key});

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
  const _CardHeader(
    this.icon,
    this.label, {
    this.trailing,
    this.stackTrailing = false,
  });

  final IconData icon;
  final String label;
  final Widget? trailing;
  final bool stackTrailing;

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
    child: stackTrailing
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [_CardLabel(icon, label), ?trailing],
          )
        : Row(
            children: [
              Expanded(child: _CardLabel(icon, label)),
              ?trailing,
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
    this.minHeight = 0,
  });

  final String label;
  final VoidCallback onTap;
  final bool playIcon;
  final bool primary;
  final double? width;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final color = primary ? _darkInk : _ink;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: SizedBox(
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    if (playIcon)
                      Icon(Icons.play_arrow, color: color, size: 20),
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
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction(
    this.icon,
    this.label,
    this.onTap, {
    this.size = kMinInteractiveDimension,
    this.compactIcon = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final bool compactIcon;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: IconButton(
      onPressed: onTap,
      tooltip: label,
      padding: EdgeInsets.zero,
      color: compactIcon ? _muted : _ink,
      disabledColor: _muted.withValues(alpha: 0.45),
      iconSize: compactIcon ? 16 : 20,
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
