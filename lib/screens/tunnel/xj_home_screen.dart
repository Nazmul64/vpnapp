import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/vpn_provider.dart';
import '../../providers/config_provider.dart';
import '../../services/vpn_ad_service.dart';
import '../../widgets/common/country_flag_widget.dart';
import '../../widgets/common/operator_logo_widget.dart';
import '../../widgets/modals/custom_setup_dialog.dart';
import '../../widgets/modals/network_selection_modal.dart';
import '../../widgets/modals/custom_config_qr_modal.dart';
import '../../widgets/modals/protocol_selection_modal.dart';
import '../logs/xj_logs_tab.dart';
import '../../widgets/drawer/xj_navigation_drawer.dart';

class MkMainScreen extends StatefulWidget {
  const MkMainScreen({super.key});

  @override
  State<MkMainScreen> createState() => _MkMainScreenState();
}

class _MkMainScreenState extends State<MkMainScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.white,
      drawer: const XjNavigationDrawer(),
      appBar: _buildAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _buildHomeBody(context),
            ),
            // Banner Ad Widget at bottom
            const VpnBannerAdWidget(),
            // Thin bottom accent strip
            Container(
              height: 18,
              color: const Color(0xFF2E7D32),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final appName = context.watch<ConfigProvider>().appName;

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      leading: _buildCustomDrawerIcon(),
      title: Text(
        appName.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFF1B5E20),
          fontSize: 18.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
        ),
      ),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: Color(0xFF1B5E20), size: 26),
          color: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onSelected: (value) {
            if (value == 'logs') {
              _showLogsModal(context);
            } else if (value == 'announcements') {
              _showNotificationDialog(context);
            } else if (value == 'import_export') {
              _showImportExportDialog(context);
            } else if (value == 'clear_data') {
              context.read<VpnProvider>().clearAppData();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('App data and cache cleared successfully.'),
                  duration: Duration(seconds: 2),
                ),
              );
            } else if (value == 'exit') {
              SystemNavigator.pop();
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'logs',
              child: Row(
                children: [
                  Icon(Icons.terminal_rounded, color: Color(0xFF2E7D32), size: 20),
                  SizedBox(width: 10),
                  Text('Connection Logs', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'announcements',
              child: Row(
                children: [
                  Icon(Icons.notifications_active_outlined, color: Color(0xFF2E7D32), size: 20),
                  SizedBox(width: 10),
                  Text('Announcements', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'import_export',
              child: Row(
                children: [
                  Icon(Icons.import_export_rounded, color: Color(0xFF2E7D32), size: 20),
                  SizedBox(width: 10),
                  Text('Import / Export', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'clear_data',
              child: Row(
                children: [
                  Icon(Icons.delete_outline_rounded, color: Color(0xFF2E7D32), size: 20),
                  SizedBox(width: 10),
                  Text('Clear App Data', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'exit',
              child: Row(
                children: [
                  Icon(Icons.power_settings_new_rounded, color: Colors.redAccent, size: 20),
                  SizedBox(width: 10),
                  Text('Exit', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.redAccent)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Custom Drawer Icon matching reference screenshot (3 horizontal green lines with decreasing widths)
  Widget _buildCustomDrawerIcon() {
    return InkWell(
      onTap: () => _scaffoldKey.currentState?.openDrawer(),
      borderRadius: BorderRadius.circular(8),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 23,
                height: 3.2,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 16,
                height: 3.2,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 10,
                height: 3.2,
                decoration: BoxDecoration(
                  color: const Color(0xFF1B5E20),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeBody(BuildContext context) {
    final vpnProvider = context.watch<VpnProvider>();
    final isConnected = vpnProvider.isConnected;
    final isConnecting = vpnProvider.isConnecting;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          // 1. World Map with Logo Stack (Header)
          SizedBox(
            height: 145,
            width: double.infinity,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Green Dotted World Map Image from User
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/world_map_green.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const SizedBox(),
                  ),
                ),
                // Center Circular App Logo
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2E7D32).withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: const Color(0xFF2E7D32),
                      width: 2.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // 2. Traffic Speeds & Protocol Line
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Upload Speed (left)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_upload_rounded,
                      color: Color(0xFF2E7D32),
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      vpnProvider.formattedUploadTraffic,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),

                // Download Speed (right)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      vpnProvider.formattedDownloadTraffic,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.cloud_download_rounded,
                      color: Color(0xFF2E7D32),
                      size: 20,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          // 3. Status Text: Disconnected / Connected / Connecting
          Text(
            isConnecting
                ? 'Connecting...'
                : (isConnected ? 'Connected' : 'Disconnected'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: isConnecting
                  ? const Color(0xFFF57C00)
                  : (isConnected ? const Color(0xFF2E7D32) : const Color(0xFFD32F2F)),
            ),
          ),

          const SizedBox(height: 4),

          // 4. Sub-info: Config Version | IP | Duration
          Text(
            'Config Version : 1.2.93  |  ${isConnected ? "89.116.28.187" : "10.221.67.107"}  |  Duration : ${vpnProvider.formattedConnectedDuration}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xFF616161),
            ),
          ),

          const SizedBox(height: 14),

          // 5. Button 1: Server Selector Pill (Auto Select Server)
          _buildPillButton(
            onTap: () => ProtocolSelectionModal.show(context),
            child: Row(
              children: [
                // Location badge circle
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF2E7D32), width: 1.5),
                  ),
                  child: const Icon(
                    Icons.location_on_outlined,
                    color: Color(0xFF2E7D32),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                // Country flag (or blue globe for Auto Select Server)
                CountryFlagWidget(
                  countryCode: vpnProvider.selectedProtocol.isAuto
                      ? 'AUTO'
                      : vpnProvider.selectedProtocol.countryCode,
                  width: 28,
                  height: 28,
                  isCircle: true,
                ),
                const SizedBox(width: 10),
                // Server titles
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vpnProvider.selectedProtocol.isVip
                            ? '⚡ ${vpnProvider.selectedProtocol.title}'
                            : vpnProvider.selectedProtocol.title,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2937),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (vpnProvider.selectedProtocol.isVip) ...[
                            const Icon(
                              Icons.sports_esports_rounded,
                              color: Color(0xFF4B5563),
                              size: 12,
                            ),
                            const SizedBox(width: 3),
                          ],
                          Flexible(
                            child: Text(
                              vpnProvider.selectedProtocol.subtitle,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF757575),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Down arrow
                const Icon(
                  Icons.arrow_drop_down,
                  color: Color(0xFF2E7D32),
                  size: 26,
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 6. Button 2: Network / Payload / Custom Pill
          _buildPillButton(
            onTap: () {
              if (vpnProvider.customSetupEnabled) {
                CustomSetupDialog.show(context);
              } else {
                NetworkSelectionModal.show(context);
              }
            },
            child: Row(
              children: [
                // Green circle globe badge
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF2E7D32), width: 1.5),
                  ),
                  child: const Icon(
                    Icons.language_rounded,
                    color: Color(0xFF2E7D32),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                // Operator icon / Wifi icon
                vpnProvider.customSetupEnabled
                    ? const Icon(Icons.settings_suggest_rounded, color: Color(0xFF43A047), size: 24)
                    : OperatorLogoWidget(iconType: vpnProvider.selectedPayload.iconType, size: 26),
                const SizedBox(width: 10),
                // Titles
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vpnProvider.customSetupEnabled
                            ? vpnProvider.customPayloadTitle
                            : vpnProvider.selectedPayload.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F2937),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        vpnProvider.customSetupEnabled
                            ? vpnProvider.customPayloadSubtitle
                            : vpnProvider.selectedPayload.subtitle,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF757575),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Custom Switch
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Custom',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF424242),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: vpnProvider.customSetupEnabled,
                        activeThumbColor: const Color(0xFF2E7D32),
                        onChanged: (val) {
                          vpnProvider.setCustomSetupEnabled(val);
                          if (val) {
                            CustomSetupDialog.show(context);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 7. Button 3: Countdown Timer & ADD 5HRS Pill
          _buildPillButton(
            child: Row(
              children: [
                // Clock icon
                const Icon(
                  Icons.access_time_rounded,
                  color: Color(0xFF2E7D32),
                  size: 26,
                ),
                const SizedBox(width: 12),
                // Time Text
                Expanded(
                  child: Text(
                    vpnProvider.formattedTimeLeft,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2E7D32),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                // ADD 5HRS Button
                ElevatedButton(
                  onPressed: () {
                    VpnAdService.showRewardedAd(
                      context,
                      onReward: (bonusMinutes) async {
                        await vpnProvider.addFiveHours();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('🎉 Successfully added +${bonusMinutes ~/ 60} hours VPN time!'),
                              backgroundColor: const Color(0xFF2E7D32),
                            ),
                          );
                        }
                      },
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text(
                    'ADD 5HRS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // 8. Big Circular START / STOP Button at bottom
          GestureDetector(
            onTap: () async {
              if (!vpnProvider.isConnected && !vpnProvider.isConnecting) {
                if (vpnProvider.timeLeft.inSeconds <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('⏰ Time finished! Tap ADD 5HRS to add more VPN time.'),
                      backgroundColor: Color(0xFFD32F2F),
                    ),
                  );
                  return;
                }
                final delaySeconds = VpnAdService.getStartButtonAdDelaySeconds(context);
                // 1. Wait for VPN tunnel to connect first
                await vpnProvider.toggleConnection();

                // 2. Only if VPN connected successfully, wait 2-3s (Admin configured) then show AdMob Interstitial
                if (context.mounted && vpnProvider.isConnected) {
                  Timer(Duration(seconds: delaySeconds), () {
                    if (context.mounted && vpnProvider.isConnected) {
                      VpnAdService.showDelayedConnectAd(context);
                    }
                  });
                }
              } else {
                await vpnProvider.toggleConnection();
              }
            },
            child: Container(
              width: 142,
              height: 142,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.transparent,
                border: Border.all(
                  color: isConnected
                      ? const Color(0xFFA5D6A7) // Light green glowing ring when connected
                      : const Color(0xFFF8BBD0), // Light pink ring matching screenshot
                  width: 3.5,
                ),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: const Color(0xFF2E7D32),
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  isConnected ? 'Stop' : 'Start',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isConnected
                        ? const Color(0xFFD32F2F)
                        : const Color(0xFF1F2937),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// Helper to build the pill buttons with green border
  Widget _buildPillButton({required Widget child, VoidCallback? onTap}) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFF2E7D32),
          width: 1.8,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: child,
        ),
      ),
    );
  }

  void _showLogsModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.terminal_rounded, color: Color(0xFF2E7D32)),
                  SizedBox(width: 8),
                  Text(
                    'Live Connection Logs',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const Expanded(child: XjLogsTab()),
          ],
        ),
      ),
    );
  }

  void _showNotificationDialog(BuildContext context) {
    final ann = context.read<ConfigProvider>().announcement;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.notifications_active_rounded, color: Color(0xFF2E7D32)),
            SizedBox(width: 8),
            Text('Announcements', style: TextStyle(fontSize: 18)),
          ],
        ),
        content: Text(
          ann != null && ann.isNotEmpty
              ? ann
              : '🔥 MK Tunnel VPN Updates:\n\n'
                '• High-speed Contabo Europe Node 1 (89.116.28.187) operational.\n'
                '• Auto Select Server enabled by default.\n'
                '• Native Android VPN tunnel active with status bar badge.\n'
                '• Mobile carrier detection active.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(color: Color(0xFF2E7D32))),
          ),
        ],
      ),
    );
  }

  void _showImportExportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.import_export_rounded, color: Color(0xFF2E7D32), size: 26),
            SizedBox(width: 8),
            Text(
              'Import / Export Config',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F2937),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.file_download_outlined, color: Color(0xFF2E7D32)),
              ),
              title: const Text(
                'Import Config',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: const Text(
                'Import from QR Code or MKCONFIG string',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                CustomConfigQrModal.show(context, initialTab: 1);
              },
            ),
            const Divider(height: 16),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.file_upload_outlined, color: Color(0xFF2E7D32)),
              ),
              title: const Text(
                'Export Config',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
              ),
              subtitle: const Text(
                'Share or export active configuration',
                style: TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                final activeConfig = context.read<VpnProvider>().activeCustomConfig;
                CustomConfigQrModal.show(context, config: activeConfig, initialTab: 0);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF2E7D32))),
          ),
        ],
      ),
    );
  }
}

/// Backward compatibility aliases
typedef XjMainScreen = MkMainScreen;
typedef MkTunnelMainScreen = MkMainScreen;
