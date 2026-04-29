import 'package:flutter/material.dart';
import 'package:drum_trainer/core/stats_service.dart';
import 'package:drum_trainer/core/sfx_manager.dart';

class EndSessionPage extends StatefulWidget {
	final int points;
	const EndSessionPage({Key? key, this.points = 0}) : super(key: key);

	@override
	_EndSessionPageState createState() => _EndSessionPageState();
}

class _EndSessionPageState extends State<EndSessionPage> with TickerProviderStateMixin {
	bool _showPoints = false;
	bool _animating = false;
	bool _completed = false;
	bool _pointsAdded = false;
	bool _practiceAdded = false;

	late AnimationController _counterController;
	late Animation<double> _counterAnimation;

	late AnimationController _starController;
	late Animation<double> _starScale;

	late AnimationController _tickController;
	late Animation<double> _tickScale;

	late AnimationController _textController;
	late List<Animation<double>> _charOpacities;
	late List<Animation<Offset>> _charOffsets;
	final String _titleText = 'Practice Session End';

	late AnimationController _pointsTextController;
	late List<Animation<double>> _pointsCharOpacities;
	late List<Animation<Offset>> _pointsCharOffsets;
	final String _pointsText = 'Points Earned:';

	@override
	void initState() {
		super.initState();

		_counterController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
		// default animation (will be re-created when starting)
		_counterAnimation = Tween<double>(begin: 0, end: widget.points.toDouble()).animate(_counterController)
			..addListener(() => setState(() {}));
		_counterController.addStatusListener((status) {
			if (status == AnimationStatus.completed) {
				setState(() {
					_animating = false;
					_completed = true;
				});
			}
		});

		_starController = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
		_starScale = Tween<double>(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: _starController, curve: Curves.elasticOut));

		// tick pop animation
		_tickController = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
		_tickScale = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _tickController, curve: Curves.elasticOut));

		// per-character text animations (staggered)
		_textController = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
		final chars = _titleText.split('');
		_charOpacities = List.generate(chars.length, (i) {
			final start = (i * 0.03).clamp(0.0, 0.9);
			final end = (start + 0.45).clamp(0.0, 1.0);
			return CurvedAnimation(parent: _textController, curve: Interval(start, end, curve: Curves.easeOut));
		});
		_charOffsets = List.generate(chars.length, (i) {
			final start = (i * 0.03).clamp(0.0, 0.9);
			final end = (start + 0.45).clamp(0.0, 1.0);
			return Tween<Offset>(begin: const Offset(0, 0.6), end: Offset.zero).animate(CurvedAnimation(parent: _textController, curve: Interval(start, end, curve: Curves.elasticOut)));
		});

		// Points text animations (will play when points view starts)
		_pointsTextController = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
		final pchars = _pointsText.split('');
		_pointsCharOpacities = List.generate(pchars.length, (i) {
			final start = (i * 0.03).clamp(0.0, 0.9);
			final end = (start + 0.45).clamp(0.0, 1.0);
			return CurvedAnimation(parent: _pointsTextController, curve: Interval(start, end, curve: Curves.easeOut));
		});
		_pointsCharOffsets = List.generate(pchars.length, (i) {
			final start = (i * 0.03).clamp(0.0, 0.9);
			final end = (start + 0.45).clamp(0.0, 1.0);
			return Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(CurvedAnimation(parent: _pointsTextController, curve: Interval(start, end, curve: Curves.easeOut)));
		});

		// Play practice end sound immediately when the page opens
		try {
			SfxManager.instance.playAsset('assets/sfx/practiceend.mp3');
		} catch (_) {}

		// start initial animations
		_tickController.forward(from: 0);
		_textController.forward(from: 0);

	}

	@override
	void dispose() {
		_counterController.dispose();
		_starController.dispose();
		_tickController.dispose();
		_textController.dispose();
		_pointsTextController.dispose();
		super.dispose();
	}

	void _startPointsAnimation() {
		if (_animating) return;

		// Add awarded points to the global stats once
		if (!_pointsAdded && widget.points > 0) {
			StatsService.instance.addAccountPoints(widget.points);
			_pointsAdded = true;
		}

		// Add 1.5 minutes to total practice once per finished session
		if (!_practiceAdded) {
			StatsService.instance.addPractice(const Duration(seconds: 90));
			_practiceAdded = true;
		}

		if (widget.points <= 0) {
			setState(() {
				_showPoints = true;
				_animating = false;
				_completed = true;
			});
			// play practice end sound
			_starController.forward(from: 0);
			return;
		}

		setState(() {
			_showPoints = true;
			_animating = true;
			_completed = false;
		});
		// duration scaled with points, clamped
		int durationMs = 1200 + (widget.points * 6);
		if (durationMs > 4000) durationMs = 4000;
		if (durationMs < 800) durationMs = 800;
		_counterController.duration = Duration(milliseconds: durationMs);

		_counterAnimation = Tween<double>(begin: 0, end: widget.points.toDouble())
				.animate(CurvedAnimation(parent: _counterController, curve: Curves.easeOutCubic))
			..addListener(() => setState(() {}));

		// start per-letter points title animation
		try {
			_pointsTextController.forward(from: 0);
		} catch (_) {}

		_starController.forward(from: 0);
		_counterController.forward(from: 0);
	}

	@override
	Widget build(BuildContext context) {
		final bg = const Color(0xFF111113);
		return Scaffold(
			backgroundColor: bg,
			body: SafeArea(
				child: Center(
					child: AnimatedSwitcher(
						duration: const Duration(milliseconds: 420),
						child: !_showPoints
								? Column(
											key: const ValueKey('end_base'),
											mainAxisSize: MainAxisSize.min,
											children: [
												ScaleTransition(
													scale: _tickScale,
													child: const Icon(Icons.check_circle, color: Colors.green, size: 96),
												),
												const SizedBox(height: 20),
												// animated per-letter title
												Wrap(
													alignment: WrapAlignment.center,
													children: List<Widget>.generate(_titleText.length, (i) {
														final ch = _titleText[i];
														if (ch == ' ') return const SizedBox(width: 8);
														return FadeTransition(
															opacity: _charOpacities[i],
															child: SlideTransition(
																position: _charOffsets[i],
																child: Text(
																ch,
																style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
															),
															),
														);
													}),
												),
											],
										)
								: Column(
										key: const ValueKey('end_points'),
										mainAxisSize: MainAxisSize.min,
										children: [
												FadeTransition(
													opacity: CurvedAnimation(parent: _starController, curve: Curves.easeOut),
													child: ScaleTransition(
														scale: _starScale,
														child: Icon(Icons.auto_awesome, color: const Color(0xFF66D9F8), size: 96),
													),
												),
												const SizedBox(height: 18),
												// animated per-letter "Points Earned:" title
												Wrap(
													alignment: WrapAlignment.center,
													children: List<Widget>.generate(_pointsText.length, (i) {
														final ch = _pointsText[i];
														if (ch == ' ') return const SizedBox(width: 6);
														return FadeTransition(
															opacity: _pointsCharOpacities[i],
															child: SlideTransition(
																position: _pointsCharOffsets[i],
																child: Text(
																	ch,
																	style: const TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w700),
																),
															),
														);
													}),
												),
											const SizedBox(height: 12),
											Text(
												'${_counterAnimation.value.round()}',
												style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w900),
											),
										],
									),
					),
				),
			),
			bottomNavigationBar: SafeArea(
				top: false,
				child: Padding(
					padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
					child: SizedBox(
						height: 56,
						child: ElevatedButton(
							style: ElevatedButton.styleFrom(
								backgroundColor: Colors.white,
								foregroundColor: Colors.black,
								shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
								elevation: 0,
							),
							onPressed: () {
								try {
									SfxManager.instance.playAsset('assets/sfx/save.mp3');
								} catch (_) {}
								if (!_showPoints) {
									_startPointsAnimation();
								} else if (_animating) {
									// ignore presses while animating
								} else {
									Navigator.of(context).popUntil((route) => route.isFirst);
								}
							},
							child: Text(
								!_showPoints ? 'Okay' : (_animating ? 'Counting...' : 'Done'),
								style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
							),
						),
					),
				),
			),
		);
	}
}

