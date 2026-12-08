import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/connection.dart';
import 'package:fumble/data/models/half_fumble.dart';
import 'package:fumble/data/models/playground_adventure.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/ai_coins_badge.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/profile_actions.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';
import 'package:fumble/view/widgets/layout/profile_avatar.dart';
import 'package:fumble/view/widgets/media/ai_test_video_player.dart';

class FumblePlaygroundDetailArgs {
  const FumblePlaygroundDetailArgs({required this.adventureId});

  final String adventureId;
}

class _ThreadComment {
  const _ThreadComment({
    required this.name,
    required this.dateLabel,
    required this.body,
    this.photoUrl,
  });

  final String name;
  final String dateLabel;
  final String body;
  final String? photoUrl;
}

/// Fumbled + Half Fumble contacts shown in the playground picker (Base44).
class _PickerPerson {
  const _PickerPerson({
    required this.id,
    required this.name,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String? photoUrl;
}

class FumblePlaygroundDetailScreen extends ConsumerStatefulWidget {
  const FumblePlaygroundDetailScreen({super.key, required this.adventureId});

  final String adventureId;

  @override
  ConsumerState<FumblePlaygroundDetailScreen> createState() =>
      _FumblePlaygroundDetailScreenState();
}

class _FumblePlaygroundDetailScreenState
    extends ConsumerState<FumblePlaygroundDetailScreen> {
  String? _selectedId;
  final _commentController = TextEditingController();
  late final List<_ThreadComment> _comments;

  @override
  void initState() {
    super.initState();
    _comments = List<_ThreadComment>.from(
      _demoCommentsFor(widget.adventureId),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _comingSoon() => showAppToast(AppConstant.aiComingSoon);

  void _postComment() {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    final me = ref.read(currentUserProfileProvider).valueOrNull;
    setState(() {
      _comments.insert(
        0,
        _ThreadComment(
          name: me?.name.trim().isNotEmpty == true
              ? me!.name
              : (me?.firstName.trim().isNotEmpty == true
                    ? me!.firstName
                    : 'You'),
          dateLabel: 'Just now',
          body: text,
          photoUrl: me?.photoUrl,
        ),
      );
      _commentController.clear();
    });
  }

  List<_PickerPerson> _pickerPeople({
    required List<Connection> connections,
    required List<HalfFumble> halfFumbles,
  }) {
    final people = <_PickerPerson>[
      for (final c in connections)
        _PickerPerson(
          id: 'c:${c.peerUid}',
          name: c.name,
          photoUrl: c.photoUrl,
        ),
      for (final h in halfFumbles)
        if (h.status.isActive || h.status == HalfFumbleStatus.fumbled)
          _PickerPerson(
            id: 'h:${h.id}',
            name: h.name,
            photoUrl: h.photoUrl,
          ),
    ];
    // Design QA: always append Base44-style dummy contacts not already present.
    final seen = {
      for (final p in people) p.name.trim().toLowerCase(),
    };
    for (final dummy in _demoPickerPeople) {
      final key = dummy.name.trim().toLowerCase();
      if (seen.contains(key)) continue;
      people.add(dummy);
      seen.add(key);
    }
    return people;
  }

  @override
  Widget build(BuildContext context) {
    final adventure =
        PlaygroundAdventures.byId(widget.adventureId) ??
        PlaygroundAdventures.all.first;
    final connections =
        ref.watch(connectionsProvider).valueOrNull ?? const <Connection>[];
    final halfFumbles =
        ref.watch(halfFumblesProvider).valueOrNull ?? const <HalfFumble>[];
    final people = _pickerPeople(
      connections: connections,
      halfFumbles: halfFumbles,
    );
    final aiCoins =
        ref.watch(currentUserProfileProvider).valueOrNull?.aiCoins ?? 0;
    _PickerPerson? selected;
    for (final p in people) {
      if (p.id == _selectedId) {
        selected = p;
        break;
      }
    }
    final canGenerate = selected != null;
    final selectedLabel =
        selected == null ? AppConstant.pickAFumbleAbove : selected.name;

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: AppAppBar(
          // Base44: text-xl font-bold uppercase tracking-tight
          title: adventure.title,
          showBack: true,
          onBack: pop,
          headingBelowActions: true,
          titleFontSize: 20,
          titleFontWeight: AppStyle.w700,
          actions: [
            AiCoinsBadge(
              count: aiCoins,
              onTap: ProfileActions.showAiImageComingSoon,
            ),
          ],
        ),
        body: Stack(
          children: [
            // Base44: absolute inset-x-0 top-0 h-64 opacity-30 + gradient
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 256,
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 0.30,
                      child: CachedNetworkImage(
                        imageUrl: adventure.imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) =>
                            const ColoredBox(color: AppColors.background),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.background.withValues(alpha: 0.35),
                            AppColors.background.withValues(alpha: 0.70),
                            AppColors.background,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Horizontal 20 only — matches THE THREAD / picker / actions edges
            ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                const SizedBox(height: 16),
                AppConstant.whoAreYouFumblingWith.toText(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: AppStyle.w700,
                  letterSpacing: 1.68,
                  textAlign: TextAlign.start,
                ),
                const SizedBox(height: 12),
                _FumblePickerGrid(
                  people: people,
                  selectedId: _selectedId,
                  onSelect: (id) => setState(() => _selectedId = id),
                ),
                // Base44: mt-7 flex flex-col items-center gap-3
                const SizedBox(height: 28),
                Column(
                  children: [
                    _SelectedFumbleAvatar(person: selected),
                    const SizedBox(height: 12),
                    selectedLabel.toText(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: AppStyle.w700,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    _GenerateAdventureButton(
                      enabled: canGenerate,
                      onPressed: canGenerate ? _comingSoon : null,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primaryMuted.withValues(
                            alpha: 0.30,
                          ),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: AiTestVideoPlayer(
                        url: adventure.videoUrl,
                        posterImageUrl: adventure.imageUrl,
                        aspectRatio: 9 / 16,
                        fit: BoxFit.cover,
                        backgroundColor: AppColors.background,
                        borderRadius: BorderRadius.circular(15),
                        showBorder: false,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ShareWithFumbleButton(onTap: _comingSoon),
                  ],
                ),
                // Same 20 edge padding as picker + actions
                const SizedBox(height: 32),
                _ThreadCard(
                  comments: _comments,
                  controller: _commentController,
                  onPost: _postComment,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

List<_ThreadComment> _demoCommentsFor(String adventureId) {
  if (adventureId != 'moon_landing') return const [];
  return const [
    _ThreadComment(
      name: 'Anmol Singh',
      dateLabel: '28 Nov',
      body: 'Yup. The Eagles have landed! Haha.',
    ),
    _ThreadComment(
      name: 'Jason Williams',
      dateLabel: '28 Nov',
      body: 'Oh. we landed on the moon!? haha',
    ),
  ];
}

/// Base44 playground picker contacts — for layout/design checks.
const _demoPickerPeople = <_PickerPerson>[
  _PickerPerson(id: 'demo:sarah', name: 'Sarah Johnson'),
  _PickerPerson(
    id: 'demo:jason',
    name: 'Jason Williams',
    photoUrl:
        'https://media.base44.com/images/public/6a789d07ec305ded14034c10/3b00b8c25_SunnyCoastalSelfiewithPalms1.png',
  ),
  _PickerPerson(id: 'demo:latoya', name: 'Latoya Watkins'),
  _PickerPerson(
    id: 'demo:oliver',
    name: 'Oliver Mann',
    photoUrl:
        'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/d9383b940_1000174189.jpg',
  ),
  _PickerPerson(
    id: 'demo:shirley',
    name: 'Shirley Friedman',
    photoUrl:
        'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/41074dd35896c1cb6afe7ebc11ab9982_shirley-friedman.png',
  ),
  _PickerPerson(
    id: 'demo:david',
    name: 'David Kim',
    photoUrl:
        'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/06fcb3b50_david-kim.png',
  ),
  _PickerPerson(
    id: 'demo:marcus',
    name: 'Marcus Lee',
    photoUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e',
  ),
];

class _FumblePickerGrid extends StatelessWidget {
  const _FumblePickerGrid({
    required this.people,
    required this.selectedId,
    required this.onSelect,
  });

  final List<_PickerPerson> people;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return AppConstant.pickAFumbleAbove.toText(
        color: AppColors.textSecondary,
        fontSize: 13,
        fontWeight: AppStyle.w500,
        textAlign: TextAlign.center,
      );
    }

    // Base44: grid grid-cols-3 gap-3 — cards ~103×112
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: people.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        final person = people[index];
        final selected = person.id == selectedId;
        return _FumblePickCard(
          name: person.name,
          photoUrl: person.photoUrl,
          selected: selected,
          onTap: () => onSelect(person.id),
        );
      },
    );
  }
}

class _FumblePickCard extends StatelessWidget {
  const _FumblePickCard({
    required this.name,
    this.photoUrl,
    this.selected = false,
    this.onTap,
  });

  final String name;
  final String? photoUrl;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Base44: rounded-2xl border p-3; selected border-[#D9A52A] bg-[#D9A52A]/10
    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryMuted.withValues(alpha: 0.10)
                : AppColors.clear,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppColors.primaryMuted
                  : AppColors.textPrimary.withValues(alpha: 0.10),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if ((photoUrl ?? '').trim().isEmpty)
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.15),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    AppIcons.person,
                    color: AppColors.primary,
                    size: 28,
                  ),
                )
              else
                ProfileAvatar(photoUrl: photoUrl, name: name, size: 64),
              const SizedBox(height: 8),
              name.toText(
                color: AppColors.textPrimary,
                fontSize: 12,
                fontWeight: AppStyle.w600,
                textAlign: TextAlign.center,
                maxLine: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedFumbleAvatar extends StatelessWidget {
  const _SelectedFumbleAvatar({this.person});

  final _PickerPerson? person;

  @override
  Widget build(BuildContext context) {
    // Base44: h-24 w-24 border-2 border-[#D9A52A]
    const size = 96.0;
    final hasPhoto = (person?.photoUrl ?? '').trim().isNotEmpty;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withValues(alpha: 0.15),
        border: Border.all(
          color: person == null
              ? AppColors.primary.withValues(alpha: 0.45)
              : AppColors.primaryMuted,
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: person == null || !hasPhoto
          ? const Icon(
              AppIcons.person,
              color: AppColors.primary,
              size: 40,
            )
          : ProfileAvatar(
              photoUrl: person!.photoUrl,
              name: person!.name,
              size: size - 4,
            ),
    );
  }
}

class _GenerateAdventureButton extends StatelessWidget {
  const _GenerateAdventureButton({
    required this.enabled,
    this.onPressed,
  });

  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // Base44: w-full max-w-xs rounded-full bg-[#D9A52A] px-6 py-3
    // text-xs font-bold uppercase tracking-[.12em] text-black
    const labelColor = Color(0xFF000000);
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: enabled
            ? AppColors.primaryMuted
            : AppColors.primaryMuted.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: AppConstant.generateAdventure.toText(
              color: enabled
                  ? labelColor
                  : labelColor.withValues(alpha: 0.55),
              fontSize: 12,
              fontWeight: AppStyle.w700,
              letterSpacing: 1.44,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareWithFumbleButton extends StatelessWidget {
  const _ShareWithFumbleButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Base44: max-w-xs rounded-full border border-[#D9A52A]/50 px-6 py-3
    // text-xs font-bold uppercase tracking-[.12em] text-[#D9A52A]
    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppStyle.radiusPill),
            border: Border.all(
              color: AppColors.primaryMuted.withValues(alpha: 0.50),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                AppIcons.share,
                size: 16,
                color: AppColors.primaryMuted,
              ),
              8.width,
              AppConstant.shareWithAFumble.toText(
                color: AppColors.primaryMuted,
                fontSize: 12,
                fontWeight: AppStyle.w700,
                letterSpacing: 1.44,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThreadCard extends StatelessWidget {
  const _ThreadCard({
    required this.comments,
    required this.controller,
    required this.onPost,
  });

  final List<_ThreadComment> comments;
  final TextEditingController controller;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) {
    // Base44: rounded-2xl border border-[#C59435]/25 bg-card p-4
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.playgroundTheThread.toText(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: AppStyle.w700,
            letterSpacing: 1.68,
          ),
          const SizedBox(height: 4),
          AppConstant.playgroundThreadHint.toText(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: AppStyle.w400,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 2,
                  maxLines: 4,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontFamily: AppStyle.fontFamily,
                  ),
                  cursorColor: AppColors.primaryMuted,
                  decoration: InputDecoration(
                    hintText: AppConstant.playgroundCommentHint,
                    hintStyle: TextStyle(
                      color: AppColors.textDisabled,
                      fontSize: 14,
                      fontFamily: AppStyle.fontFamily,
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.30),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.primaryMuted,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final enabled = value.text.trim().isNotEmpty;
                  // Base44: h-11 w-11 + lucide-send h-4 w-4 (16)
                  return Material(
                    color: enabled
                        ? AppColors.primaryMuted
                        : AppColors.primaryMuted.withValues(alpha: 0.40),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: enabled ? onPost : null,
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Icon(
                            Icons.send_outlined,
                            color: Color(0xFF000000),
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (comments.isEmpty)
            AppConstant.playgroundNoComments.toText(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: AppStyle.w500,
            )
          else
            for (var i = 0; i < comments.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              _ThreadCommentTile(comment: comments[i]),
            ],
        ],
      ),
    );
  }
}

class _ThreadCommentTile extends StatelessWidget {
  const _ThreadCommentTile({required this.comment});

  final _ThreadComment comment;

  @override
  Widget build(BuildContext context) {
    // Base44: flex gap-3; avatar h-9 w-9
    // name+date: items-baseline gap-2; date text-[11px] text-[#808080]
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProfileAvatar(
          photoUrl: comment.photoUrl,
          name: comment.name,
          size: 36,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: comment.name.toText(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: AppStyle.w700,
                      maxLine: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  comment.dateLabel.toText(
                    color: const Color(0xFF808080),
                    fontSize: 11,
                    fontWeight: AppStyle.w400,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              comment.body.toText(
                color: AppColors.textPrimary.withValues(alpha: 0.85),
                fontSize: 14,
                fontWeight: AppStyle.w400,
                lineHeight: 1.35,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
