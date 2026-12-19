import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_flutter/lucide_flutter.dart';
import 'package:magrail_app/core/feedback/app_toast.dart';
import 'package:magrail_app/core/utils/app_safe_area_insets.dart';
import 'package:magrail_app/core/utils/formatters.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';
import 'package:magrail_app/core/widgets/app_confirm_dialog.dart';
import 'package:magrail_app/features/chara/auction/controller/auction_bid_sheet_controller.dart';
import 'package:magrail_app/features/chara/auction/model/auction_api_item.dart';
import 'package:magrail_app/features/chara/auction/repository/auction_repository.dart';
import 'package:magrail_app/features/chara/auction/widgets/auction_history_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet.dart';
import 'package:magrail_app/shared/widgets/app_bottom_sheet_header.dart';
import 'package:magrail_app/shared/widgets/app_switch.dart';
import 'package:smooth_sheets/smooth_sheets.dart';

part 'auction_bid_sheet_controls.dart';
part 'auction_bid_sheet_sections.dart';

/// 在支持下拉关闭的底部抽屉中显示角色竞拍表单
///
/// [context] 当前组件树上下文
/// [repository] 拍卖仓库
/// [characterId] 角色 ID
/// [characterName] 抽屉副标题显示的角色名称
/// [basePrice] 拍卖底价
/// [maxAmount] 英灵殿数量
/// [currentUserId] 用于标记自己的往期竞拍，可为空
/// [initialAuction] 初始拍卖详情
/// [onChanged] 拍卖变更回调
Future<void> showAuctionBidSheet(
  BuildContext context, {
  required AuctionRepository repository,
  required int characterId,
  required String characterName,
  required double basePrice,
  required int maxAmount,
  int? currentUserId,
  AuctionApiItem? initialAuction,
  Future<void> Function()? onChanged,
}) {
  return showAppBottomSheet<void>(
    context,
    builder: (context) => AuctionBidSheet(
      repository: repository,
      characterId: characterId,
      characterName: characterName,
      basePrice: basePrice,
      maxAmount: maxAmount,
      currentUserId: currentUserId,
      initialAuction: initialAuction,
      onChanged: onChanged,
    ),
  );
}

/// 角色拍卖底部抽屉
class AuctionBidSheet extends StatefulWidget {
  /// 创建角色拍卖底部抽屉
  ///
  /// [key] Flutter 组件标识
  /// [repository] 拍卖仓库
  /// [characterId] 角色 ID
  /// [characterName] 抽屉副标题显示的角色名称
  /// [basePrice] 拍卖底价
  /// [maxAmount] 英灵殿数量
  /// [currentUserId] 用于标记自己的往期竞拍，可为空
  /// [initialAuction] 初始拍卖详情
  /// [onChanged] 拍卖变更回调
  const AuctionBidSheet({
    super.key,
    required this.repository,
    required this.characterId,
    required this.characterName,
    required this.basePrice,
    required this.maxAmount,
    this.currentUserId,
    this.initialAuction,
    this.onChanged,
  });

  /// 拍卖仓库
  final AuctionRepository repository;

  /// 角色 ID
  final int characterId;

  /// 抽屉副标题显示的角色名称
  final String characterName;

  /// 拍卖底价
  final double basePrice;

  /// 英灵殿数量
  final int maxAmount;

  /// 用于标记自己的往期竞拍的用户 ID，可为空
  final int? currentUserId;

  /// 初始拍卖详情
  final AuctionApiItem? initialAuction;

  /// 拍卖变更回调
  final Future<void> Function()? onChanged;

  /// 创建角色拍卖底部面板状态
  @override
  State<AuctionBidSheet> createState() => _AuctionBidSheetState();
}

/// 角色拍卖底部抽屉状态
class _AuctionBidSheetState extends State<AuctionBidSheet> {
  late final AuctionBidSheetController _controller;
  final _scrollController = SheetScrollController();
  // 切换抽屉的滚动范围时保留输入框状态和焦点
  final _formKey = GlobalKey();

  /// 初始化角色拍卖底部抽屉状态
  @override
  void initState() {
    super.initState();
    _controller = AuctionBidSheetController(
      repository: widget.repository,
      characterId: widget.characterId,
      basePrice: widget.basePrice,
      maxAmount: widget.maxAmount,
      initialAuction: widget.initialAuction,
    )..addListener(_handleControllerChanged);
    unawaited(_controller.initialize());
  }

  /// 释放竞拍表单和滚动控制器
  @override
  void dispose() {
    _scrollController.dispose();
    _controller
      ..removeListener(_handleControllerChanged)
      ..dispose();
    super.dispose();
  }

  /// 按控制器状态刷新弹窗
  void _handleControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 构建拍卖标题、可滚动表单和底部操作按钮
  ///
  /// [context] 当前组件树上下文
  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final backgroundColor = isDark
        ? colorScheme.surfaceContainerLow
        : colorScheme.surfaceContainerLowest;

    final header = AppCenteredBottomSheetHeader(
      title: '参与竞拍',
      subtitle: TinygrailFormatters.characterLabel(
        widget.characterId,
        widget.characterName,
      ),
      onClose: () => Navigator.of(context).pop(),
      closeButtonBackground: colorScheme.surfaceContainerHighest,
    );
    final form = Padding(
      key: _formKey,
      padding: AppSafeAreaInsets.symmetricHorizontal(context, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AuctionInfoSection(
            auction: controller.auction,
            maxAmount: controller.maxAmount,
            isLoading: controller.isLoading,
            loadError: controller.loadError,
            onOpenHistory: _openHistory,
          ),
          if (controller.hasCurrentBid) ...[
            const SizedBox(height: 12),
            _MyAuctionBidSection(auction: controller.auction),
          ],
          const SizedBox(height: 12),
          if (controller.hasCurrentBid) ...[
            _LockTotalSwitch(
              value: controller.lockTotal,
              onChanged: controller.updateLockTotal,
            ),
            const SizedBox(height: 10),
          ],
          _AuctionBidTextField(
            controller: controller.priceController,
            label: '价格',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          _AuctionBidTextField(
            controller: controller.amountController,
            label: '数量',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 8),
          _AuctionQuickInputButtons(
            onFillBasePrice: controller.fillBasePrice,
            onFillRemaining: controller.fillRemainingAmount,
            onFillMaxAmount: controller.fillMaxAmount,
          ),
          const SizedBox(height: 12),
          _AuctionTotalText(total: controller.currentTotal),
        ],
      ),
    );
    final footer = Padding(
      padding: AppSafeAreaInsets.fromLTRB(
        context,
        left: 20,
        top: 18,
        right: 20,
        bottom: 16,
      ),
      child: _AuctionBidActions(
        canCancel: controller.canCancelAuction,
        isSubmitting: controller.isSubmitting,
        isCancelling: controller.isCancelling,
        onCancel: _handleCancelAuction,
        onSubmit: _handleSubmit,
      ),
    );

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          border: Border(
            top: BorderSide(
              color: colorScheme.outlineVariant.withValues(
                alpha: isDark ? 0.32 : 0.58,
              ),
            ),
          ),
        ),
        child: SafeArea(
          left: false,
          right: false,
          top: false,
          child: SheetScrollable(
            controller: _scrollController,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScaler = MediaQuery.textScalerOf(context);
                // 为表单保留可操作空间，键盘压缩视口时让标题和按钮一起滚动
                final minimumHeightForFixedBars =
                    154 + textScaler.scale(17) * 3;
                if (constraints.maxHeight < minimumHeightForFixedBars) {
                  return SingleChildScrollView(
                    controller: _scrollController,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [header, form, footer],
                    ),
                  );
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    Flexible(
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        child: form,
                      ),
                    ),
                    footer,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// 在竞拍表单上方打开当前角色的往期拍卖，保留已填的价格和数量
  void _openHistory() {
    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    FocusScope.of(context).unfocus();
    unawaited(
      showAuctionHistorySheet(
        context,
        repository: widget.repository,
        characterId: widget.characterId,
        characterName: widget.characterName,
        currentUserId: widget.currentUserId,
      ),
    );
  }

  /// 提交竞拍
  Future<void> _handleSubmit() async {
    try {
      final message = await _controller.submit();
      if (!mounted || message == null) {
        return;
      }

      AppToast.info(context, text: message);
      await widget.onChanged?.call();
    } catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        text: AuctionBidSheetController.resolveErrorMessage(
          error,
          fallback: '竞拍失败',
        ),
      );
    }
  }

  /// 取消竞拍
  Future<void> _handleCancelAuction() async {
    if (!_controller.canCancelAuction) {
      AppToast.error(context, text: '没有可取消的竞拍');
      return;
    }

    final shouldCancel = await showAppConfirmDialog(
      context,
      title: '撤销竞拍',
      message: '确定要撤销竞拍吗？',
      confirmText: '撤销竞拍',
      showCancelButton: false,
      icon: LucideIcons.gavel,
    );
    if (!shouldCancel || !mounted) {
      return;
    }

    try {
      final message = await _controller.cancelAuction();
      if (!mounted || message == null) {
        return;
      }

      AppToast.info(context, text: message);
      await widget.onChanged?.call();
    } catch (error) {
      if (!mounted) {
        return;
      }

      AppToast.error(
        context,
        text: AuctionBidSheetController.resolveErrorMessage(
          error,
          fallback: '撤销竞拍失败',
        ),
      );
    }
  }
}
