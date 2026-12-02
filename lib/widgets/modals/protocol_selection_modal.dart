import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/server_protocol.dart';
import '../../providers/config_provider.dart';
import '../../providers/vpn_provider.dart';
import '../common/country_flag_widget.dart';

class ProtocolSelectionModal extends StatelessWidget {
  const ProtocolSelectionModal({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) => const ProtocolSelectionModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vpnProvider = context.watch<VpnProvider>();
    final configProvider = context.watch<ConfigProvider>();
    final isCustomSetup = vpnProvider.customSetupEnabled;

    // Filter server list based on Custom Setup state + merge any newly added live Admin VPS nodes
    final baseList = isCustomSetup
        ? ServerProtocol.customSshProtocols
        : ServerProtocol.ovpnProtocols;
    final remoteExtras = configProvider.remoteProtocols.where((r) => isCustomSetup ? r.badge == 'SSH' : true);
    final protocols = [
      baseList.first,
      ...remoteExtras,
      ...baseList.skip(1),
    ];

    final selectedId = vpnProvider.selectedProtocol.id;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF43A047), // Exact Green border
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Scrollable list of servers matching reference design
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: protocols.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final protocol = protocols[index];
                    final isSelected = (selectedId == protocol.id);

                    return _buildServerItem(
                      context,
                      protocol: protocol,
                      isSelected: isSelected,
                      onTap: () {
                        vpnProvider.selectProtocol(protocol);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServerItem(
    BuildContext context, {
    required ServerProtocol protocol,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF43A047), // Green item capsule border
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            // Left Flag or Auto icon
            CountryFlagWidget(
              countryCode: protocol.countryCode,
              width: 38,
              height: 26,
            ),
            const SizedBox(width: 10),

            // Middle: Title & Subtitle
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitleRow(protocol),
                  const SizedBox(height: 2),
                  _buildSubtitleRow(protocol),
                ],
              ),
            ),

            const SizedBox(width: 6),

            // Badge: OVPN / SSH / Auto
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF2E7D32),
                    Color(0xFF1B5E20),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                protocol.badge,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Radio / Checkbox: Green checkmark when active, gray circle when inactive
            _buildRadioIndicator(isSelected),
          ],
        ),
      ),
    );
  }

  /// Title with Green dot and Blue Number boxes (for IP Server) or Plain Country text
  Widget _buildTitleRow(ServerProtocol protocol) {
    if (protocol.isAuto) {
      return Text(
        protocol.title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Color(0xFF1F2937),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (protocol.isIpServer) {
      final digits = protocol.serverNum.split('');
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Green dot
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF22C55E),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'IP Server ',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F2937),
            ),
          ),
          // Blue Number Boxes: e.g. [0] [1] or [0] [3]
          for (final d in digits) ...[
            Container(
              margin: const EdgeInsets.only(right: 2),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: const Color(0xFF38BDF8), width: 0.8),
              ),
              child: Text(
                d,
                style: const TextStyle(
                  color: Color(0xFF0284C7),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
          ],
          const SizedBox(width: 2),
          // Yellow Lightning icon
          const Icon(
            Icons.bolt_rounded,
            color: Color(0xFFFBBF24),
            size: 15,
          ),
        ],
      );
    }

    // VIP Country title (Saudi Arabia, United Kingdom, Canada, etc.)
    if (protocol.isVip) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '⚡ ',
            style: TextStyle(fontSize: 13),
          ),
          Flexible(
            child: Text(
              protocol.title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1F2937),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    // Standard Country title (United Kingdom, Morocco, Australia, Germany, Singapore)
    return Text(
      protocol.title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Color(0xFF1F2937),
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  /// Subtitle: Orange signal bars + text + Gamepad icon
  Widget _buildSubtitleRow(ServerProtocol protocol) {
    if (protocol.isAuto) {
      return Text(
        protocol.subtitle,
        style: const TextStyle(
          fontSize: 10.5,
          color: Color(0xFF6B7280),
        ),
      );
    }

    if (protocol.isVip) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.sports_esports_rounded,
            color: Color(0xFF4B5563),
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            protocol.subtitle,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF6B7280),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Orange signal icon
        const Icon(
          Icons.signal_cellular_alt_rounded,
          color: Color(0xFFF97316),
          size: 13,
        ),
        const SizedBox(width: 3),
        Text(
          protocol.subtitle,
          style: const TextStyle(
            fontSize: 10.5,
            color: Color(0xFF6B7280),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 4),
        // Gamepad icon
        const Icon(
          Icons.sports_esports_rounded,
          color: Color(0xFF6B7280),
          size: 14,
        ),
      ],
    );
  }

  /// Radio indicator: Solid green with white check when selected, gray ring when unselected
  Widget _buildRadioIndicator(bool isSelected) {
    if (isSelected) {
      return Container(
        width: 20,
        height: 20,
        decoration: const BoxDecoration(
          color: Color(0xFF22C55E), // Solid bright green
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Icon(
            Icons.check,
            color: Colors.white,
            size: 14,
          ),
        ),
      );
    }

    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: const Color(0xFFCBD5E1), // Crisp gray border
          width: 1.8,
        ),
      ),
    );
  }
}
