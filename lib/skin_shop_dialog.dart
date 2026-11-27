// Dart math library for preview animations and sine oscillation
import 'dart:math';

// Core Flutter UI and layout widgets
import 'package:flutter/material.dart';

import 'feedback.dart';

// Audio manager for UI feedback and unlock fanfare
import 'audio_manager.dart';

// Animated flyer widget
import 'bird.dart';

// Game models for skins, rarities, and configs
import 'game_models.dart';

import 'game_state.dart';

/// Dialog displaying the Legendary Bird Collection across all 5 rarity tiers.
class SkinShopDialog extends StatefulWidget {
  final GameState gameState;

  const SkinShopDialog({
    super.key,
    required this.gameState,
  });

  @override
  State<SkinShopDialog> createState() => _SkinShopDialogState();
}

class _SkinShopDialogState extends State<SkinShopDialog>
    with SingleTickerProviderStateMixin {
  int get _gems => widget.gameState.gems;
  List<String> get _unlockedSkins => widget.gameState.unlockedSkins;
  String get _activeSkinId => widget.gameState.activeSkinId;

  late String _inspectedSkinId;
  BirdRarity? _filterRarity;

  late final AnimationController _hoverController;

  @override
  void initState() {
    super.initState();
    _inspectedSkinId = widget.gameState.activeSkinId;

    _hoverController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  BirdSkinConfig get _inspectedSkin =>
      BirdSkinConfig.fromStringId(_inspectedSkinId);

  void _showInsufficientGemsDialog(BirdSkinConfig skin) {
    AudioManager.instance.playHit();
    GameFeedback.vibrate();
    final int missing = skin.gemCost - _gems;
    final rarityData = BirdRarityData.of(skin.rarity);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 390),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFF5252), width: 2.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF5252).withValues(alpha: 0.35),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon with locked halo
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFF5252).withValues(alpha: 0.15),
                      border:
                          Border.all(color: const Color(0xFFFF5252), width: 2),
                    ),
                    child: Center(
                      child: MyBird(
                        skinConfig: skin,
                        width: 52,
                        height: 52,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF5252),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.lock_rounded,
                          size: 14, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Title
              const Text(
                'NOT ENOUGH GEMS!',
                style: TextStyle(
                  color: Color(0xFFFF5252),
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 6),

              // Subtitle with bird name
              Text(
                'Cannot unlock "${skin.name}" (${rarityData.label})',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 16),

              // Cost breakdown card
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Unlock Cost:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13)),
                        Row(
                          children: [
                            const Icon(Icons.diamond_rounded,
                                color: Color(0xFFFFD700), size: 15),
                            const SizedBox(width: 4),
                            Text('${skin.gemCost}',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14)),
                          ],
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white12, height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Your Current Balance:',
                            style:
                                TextStyle(color: Colors.white70, fontSize: 13)),
                        Row(
                          children: [
                            const Icon(Icons.diamond_rounded,
                                color: Color(0xFFFFD700), size: 15),
                            const SizedBox(width: 4),
                            Text('$_gems',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14)),
                          ],
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white12, height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Gems Still Needed:',
                            style: TextStyle(
                                color: Color(0xFFFF8A80),
                                fontSize: 13,
                                fontWeight: FontWeight.bold)),
                        Row(
                          children: [
                            const Icon(Icons.diamond_rounded,
                                color: Color(0xFFFF5252), size: 15),
                            const SizedBox(width: 4),
                            Text('+$missing GEMS',
                                style: const TextStyle(
                                    color: Color(0xFFFF5252),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Pro-tip card
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF132F23),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_rounded,
                        color: Color(0xFF10B981), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Collect floating Sky Gems in flight (+2 each) or complete Daily Quests to earn gems quickly!',
                        style: TextStyle(
                          color:
                              const Color(0xFF10B981).withValues(alpha: 0.95),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Action button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF5252),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'GOT IT, LET\'S EARN GEMS!',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 0.8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _unlockSkin(BirdSkinConfig skin) async {
    if (_gems < skin.gemCost) {
      _showInsufficientGemsDialog(skin);
      return;
    }

    final success = await widget.gameState.unlockSkin(skin);
    if (!success) {
      _showInsufficientGemsDialog(skin);
      return;
    }

    setState(() {
      _inspectedSkinId = skin.id.name;
    });

    AudioManager.instance.playUnlock();
    GameFeedback.heavy();

    // Show celebratory unlock modal
    if (mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF0F172A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
                color: BirdRarityData.of(skin.rarity).color, width: 2),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              MyBird(
                skinConfig: skin,
                width: 72,
                height: 72,
              ),
              const SizedBox(height: 16),
              Text(
                'UNLOCKED!',
                style: TextStyle(
                  color: BirdRarityData.of(skin.rarity).color,
                  fontWeight: FontWeight.w900,
                  fontSize: 22,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                skin.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                skin.title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: BirdRarityData.of(skin.rarity).color,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('EQUIP & FLY',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _selectSkin(String skinId) async {
    await widget.gameState.setActiveSkin(skinId);
    setState(() {
      _inspectedSkinId = skinId;
    });

    AudioManager.instance.playClick();
    GameFeedback.selection();
  }

  String _getTrailLabel(ParticleTrailType type) {
    switch (type) {
      case ParticleTrailType.feathers:
        return 'Feathers';
      case ParticleTrailType.stardust:
        return 'Stardust';
      case ParticleTrailType.fireEmbers:
        return 'Embers';
      case ParticleTrailType.digitalSparks:
        return 'Sparks';
      case ParticleTrailType.frostMist:
        return 'Frost';
      case ParticleTrailType.lightningArcs:
        return 'Lightning';
      case ParticleTrailType.shadowSmoke:
        return 'Shadow';
      case ParticleTrailType.prismaticGlow:
        return 'Prismatic';
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredSkins = _filterRarity == null
        ? BirdSkinConfig.all
        : BirdSkinConfig.all.where((s) => s.rarity == _filterRarity).toList();

    final totalCount = BirdSkinConfig.all.length;
    final unlockedCount = _unlockedSkins.length;
    final completionPct = ((unlockedCount / totalCount) * 100).toInt();

    final inspected = _inspectedSkin;
    final inspectedUnlocked = _unlockedSkins.contains(inspected.id.name);
    final inspectedEquipped = _activeSkinId == inspected.id.name;
    final inspectedRarity = BirdRarityData.of(inspected.rarity);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 760),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFFFB300), width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66FFB300),
              blurRadius: 28,
              spreadRadius: 3,
            ),
          ],
        ),
        child: Column(
          children: [
            // Top Header Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB300).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFFFB300).withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Icon(Icons.palette_rounded,
                        color: Color(0xFFFFB300), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'LEGENDARY AVIARY',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Text(
                              '$unlockedCount / $totalCount Unlocked ($completionPct%)',
                              style: const TextStyle(
                                color: Color(0xFFFFB300),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: totalCount > 0
                                      ? unlockedCount / totalCount
                                      : 0.0,
                                  backgroundColor: const Color(0xFF1E293B),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFFB300)),
                                  minHeight: 4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Current Gem balance
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: const Color(0xFFFFD700), width: 1.2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.diamond_rounded,
                            color: Color(0xFFFFD700), size: 14),
                        const SizedBox(width: 5),
                        Text(
                          '$_gems',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: Colors.white70, size: 20),
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Hero Spotlight Preview of currently inspected bird
            AnimatedBuilder(
              animation: _hoverController,
              builder: (context, _) {
                final hoverY = sin(_hoverController.value * pi * 2) * 4.0;
                return Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        inspectedRarity.color.withValues(alpha: 0.16),
                        const Color(0xFF1E293B),
                        const Color(0xFF0F172A),
                      ],
                    ),
                    border: Border.all(
                      color: inspectedEquipped
                          ? const Color(0xFFFFB300)
                          : inspectedRarity.color.withValues(alpha: 0.8),
                      width: inspectedEquipped ? 2.0 : 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: inspectedRarity.color.withValues(alpha: 0.22),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Animated Spotlight Avatar
                      Transform.translate(
                        offset: Offset(0, hoverY),
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                inspectedRarity.color.withValues(alpha: 0.35),
                                Colors.black54,
                              ],
                            ),
                            border: Border.all(
                              color: inspectedRarity.color,
                              width: 2.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: inspectedRarity.color
                                    .withValues(alpha: 0.45),
                                blurRadius: 14,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Center(
                            child: MyBird(
                              skinConfig: inspected,
                              width: 52,
                              height: 52,
                              wingCycle: _hoverController.value,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Bird Lore & Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: inspectedRarity.badgeBackground,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: inspectedRarity.badgeBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    inspectedRarity.label,
                                    style: TextStyle(
                                      color: inspectedRarity.color,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                        color: Colors.white12, width: 0.8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(inspected.icon,
                                          size: 10,
                                          color: inspected.particleColor),
                                      const SizedBox(width: 3),
                                      Text(
                                        _getTrailLabel(inspected.trailType),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              inspected.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                letterSpacing: 0.4,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              inspected.title,
                              style: TextStyle(
                                color: inspectedRarity.color,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              inspected.description,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 9.5,
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),

                            // Action Button inside Stage
                            if (inspectedEquipped)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF00E676),
                                      Color(0xFF00C853)
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF00E676)
                                          .withValues(alpha: 0.35),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.check_circle_rounded,
                                        color: Colors.white, size: 13),
                                    SizedBox(width: 4),
                                    Text(
                                      'ACTIVE & EQUIPPED',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (inspectedUnlocked)
                              ElevatedButton.icon(
                                onPressed: () => _selectSkin(inspected.id.name),
                                icon: const Icon(Icons.flight_takeoff_rounded,
                                    size: 13),
                                label: const Text('EQUIP FLAPPER',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 10.5)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFFB300),
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              )
                            else
                              ElevatedButton.icon(
                                onPressed: () => _unlockSkin(inspected),
                                icon: Icon(
                                  _gems >= inspected.gemCost
                                      ? Icons.lock_open_rounded
                                      : Icons.lock_rounded,
                                  size: 13,
                                  color: _gems >= inspected.gemCost
                                      ? Colors.black
                                      : Colors.white70,
                                ),
                                label: Text(
                                  _gems >= inspected.gemCost
                                      ? 'UNLOCK (${inspected.gemCost} 💎)'
                                      : 'NEED ${inspected.gemCost - _gems} MORE 💎',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 10.5,
                                    color: _gems >= inspected.gemCost
                                        ? Colors.black
                                        : Colors.white70,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _gems >= inspected.gemCost
                                      ? const Color(0xFFFFD700)
                                      : const Color(0xFF334155),
                                  foregroundColor: _gems >= inspected.gemCost
                                      ? Colors.black
                                      : Colors.white70,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Rarity filter chips bar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Row(
                children: [
                  _buildFilterChip('ALL', null, BirdSkinConfig.all.length),
                  for (final r in BirdRarity.values)
                    _buildFilterChip(
                      BirdRarityData.of(r).label,
                      r,
                      BirdSkinConfig.all.where((s) => s.rarity == r).length,
                    ),
                ],
              ),
            ),
            const Divider(color: Color(0xFF1E293B), height: 1),

            // Scrollable Aviary Collection Grid
            Expanded(
              child: GridView.builder(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.25,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: filteredSkins.length,
                itemBuilder: (context, index) {
                  final skin = filteredSkins[index];
                  final isUnlocked = _unlockedSkins.contains(skin.id.name);
                  final isEquipped = _activeSkinId == skin.id.name;
                  final isInspected = _inspectedSkinId == skin.id.name;
                  final rarityData = BirdRarityData.of(skin.rarity);
                  final canAfford = _gems >= skin.gemCost;

                  return AnimatedBuilder(
                    animation: _hoverController,
                    builder: (context, child) {
                      final hoverY =
                          sin(_hoverController.value * pi * 2 + index * 0.45) *
                              2.5;

                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            if (isInspected && isUnlocked && !isEquipped) {
                              _selectSkin(skin.id.name);
                            } else {
                              setState(() {
                                _inspectedSkinId = skin.id.name;
                              });
                              AudioManager.instance.playClick();
                              GameFeedback.selection();
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  isInspected
                                      ? rarityData.color.withValues(alpha: 0.22)
                                      : (isUnlocked
                                          ? rarityData.color
                                              .withValues(alpha: 0.08)
                                          : const Color(0xFF1E293B)
                                              .withValues(alpha: 0.4)),
                                  const Color(0xFF0F172A),
                                ],
                              ),
                              border: Border.all(
                                color: isEquipped
                                    ? const Color(0xFFFFB300)
                                    : (isInspected
                                        ? rarityData.color
                                        : (isUnlocked
                                            ? rarityData.color
                                                .withValues(alpha: 0.35)
                                            : Colors.white12)),
                                width: isEquipped
                                    ? 2.2
                                    : (isInspected ? 1.6 : 0.9),
                              ),
                              boxShadow: isEquipped
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFFFFB300)
                                            .withValues(alpha: 0.28),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      ),
                                    ]
                                  : (isInspected
                                      ? [
                                          BoxShadow(
                                            color: rarityData.color
                                                .withValues(alpha: 0.18),
                                            blurRadius: 6,
                                          ),
                                        ]
                                      : null),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Top row: Rarity tag + Equipped check / lock
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: rarityData.badgeBackground,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                            color: rarityData.badgeBorder,
                                            width: 0.8),
                                      ),
                                      child: Text(
                                        rarityData.label,
                                        style: TextStyle(
                                          color: rarityData.color,
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                    if (isEquipped)
                                      const Icon(Icons.check_circle_rounded,
                                          color: Color(0xFF00E676), size: 13)
                                    else if (!isUnlocked)
                                      Icon(
                                        canAfford
                                            ? Icons.lock_open_rounded
                                            : Icons.lock_rounded,
                                        color: canAfford
                                            ? const Color(0xFFFFD700)
                                            : Colors.white38,
                                        size: 12,
                                      ),
                                  ],
                                ),

                                // Center sprite with hover bobbing
                                Transform.translate(
                                  offset: Offset(0, hoverY),
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.black26,
                                      border: Border.all(
                                        color: isUnlocked
                                            ? rarityData.color
                                                .withValues(alpha: 0.45)
                                            : Colors.white10,
                                        width: 1.0,
                                      ),
                                    ),
                                    child: Center(
                                      child: MyBird(
                                        skinConfig: skin,
                                        width: 36,
                                        height: 36,
                                        wingCycle: _hoverController.value,
                                      ),
                                    ),
                                  ),
                                ),

                                // Bottom: Name & Status Pill
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      skin.name,
                                      style: TextStyle(
                                        color: isUnlocked
                                            ? Colors.white
                                            : Colors.white60,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 10.5,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 2),
                                    if (isEquipped)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF00E676)
                                              .withValues(alpha: 0.2),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                          border: Border.all(
                                              color: const Color(0xFF00E676),
                                              width: 0.8),
                                        ),
                                        child: const Text(
                                          'EQUIPPED',
                                          style: TextStyle(
                                            color: Color(0xFF00E676),
                                            fontSize: 8,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      )
                                    else if (isUnlocked)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF38BDF8)
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(5),
                                          border: Border.all(
                                              color: const Color(0xFF38BDF8)
                                                  .withValues(alpha: 0.5),
                                              width: 0.8),
                                        ),
                                        child: const Text(
                                          'UNLOCKED',
                                          style: TextStyle(
                                            color: Color(0xFF38BDF8),
                                            fontSize: 8,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: canAfford
                                              ? const Color(0xFFFFD700)
                                                  .withValues(alpha: 0.18)
                                              : Colors.black38,
                                          borderRadius:
                                              BorderRadius.circular(5),
                                          border: Border.all(
                                            color: canAfford
                                                ? const Color(0xFFFFD700)
                                                    .withValues(alpha: 0.7)
                                                : Colors.white12,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.diamond_rounded,
                                              size: 8.5,
                                              color: canAfford
                                                  ? const Color(0xFFFFD700)
                                                  : Colors.white54,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              '${skin.gemCost}',
                                              style: TextStyle(
                                                color: canAfford
                                                    ? const Color(0xFFFFD700)
                                                    : Colors.white60,
                                                fontSize: 8,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, BirdRarity? rarity, int count) {
    final isSelected = _filterRarity == rarity;
    final color = rarity != null
        ? BirdRarityData.of(rarity).color
        : const Color(0xFFFFB300);

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            setState(() {
              _filterRarity = rarity;
            });
            AudioManager.instance.playClick();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: isSelected ? color : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected ? color : Colors.white12,
                width: 1.2,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 8,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.black : Colors.white70,
                    fontWeight: FontWeight.w900,
                    fontSize: 9.5,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.black.withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      color: isSelected ? Colors.black : Colors.white60,
                      fontWeight: FontWeight.w900,
                      fontSize: 8.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
