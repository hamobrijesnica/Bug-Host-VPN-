import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:wireguard_flutter/wireguard_flutter.dart';

void main() {
  runApp(const BugHostVpnApp());
}

class BugHostVpnApp extends StatelessWidget {
  const BugHostVpnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BugHost VPN',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF050B18),
        primaryColor: const Color(0xFF00A8FF),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00A8FF),
          secondary: Color(0xFF00E5FF),
          surface: Color(0xFF0C192E),
        ),
      ),
      home: const VpnHomePage(),
    );
  }
}

class VpnHomePage extends StatefulWidget {
  const VpnHomePage({super.key});

  @override
  State<VpnHomePage> createState() => _VpnHomePageState();
}

class _VpnHomePageState extends State<VpnHomePage> {
  final wireguard = WireGuardFlutter.instance;
  final String apiUrl = 'http://152.70.53.186:3099/connect';

  bool isConnected = false;
  bool isConnecting = false;
  String statusText = 'NIJE POVEZANO';
  String selectedServer = 'Amsterdam (NL)';
  String? currentConfig;

  final List<Map<String, dynamic>> servers = [
    {'id': 'nl', 'name': 'Amsterdam (NL)', 'flag': '🇳🇱', 'online': true},
    {'id': 'se', 'name': 'Stockholm (SE)', 'flag': '🇸🇪', 'online': false},
    {'id': 'us', 'name': 'New York (US)', 'flag': '🇺🇸', 'online': false},
  ];

  @override
  void initState() {
    super.initState();
    _initVpn();
  }

  Future<void> _initVpn() async {
    try {
      await wireguard.initialize(interfaceName: 'wg0');
      wireguard.vpnStageSnapshot.listen((event) {
        if (!mounted) return;
        setState(() {
          if (event == VpnStage.connected) {
            isConnected = true;
            isConnecting = false;
            statusText = 'POVEZANO • ZAŠTIĆENO';
          } else if (event == VpnStage.disconnected) {
            isConnected = false;
            isConnecting = false;
            statusText = 'NIJE POVEZANO';
          } else {
            isConnecting = true;
            statusText = 'POVEZIVANJE...';
          }
        });
      });
    } catch (_) {}
  }

  Future<void> _toggleConnection() async {
    if (isConnecting) return;

    if (isConnected) {
      setState(() {
        isConnecting = true;
        statusText = 'PREKIDANJE VEZE...';
      });
      try {
        await wireguard.stopVpn();
      } catch (_) {}
      setState(() {
        isConnected = false;
        isConnecting = false;
        statusText = 'NIJE POVEZANO';
      });
      return;
    }

    setState(() {
      isConnecting = true;
      statusText = 'PREUZIMANJE KLJUČA...';
    });

    try {
      final response = await http.get(Uri.parse(apiUrl)).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['ok'] == true && data['cfg'] != null) {
          currentConfig = data['cfg'];
          setState(() => statusText = 'USPOSTAVLJANJE TUNELA...');
          await wireguard.startVpn(
            serverAddress: '152.70.53.186:51820',
            wgQuickConfig: currentConfig!,
            providerBundleIdentifier: 'org.bughosting.vpn',
          );
          setState(() {
            isConnected = true;
            isConnecting = false;
            statusText = 'POVEZANO • ZAŠTIĆENO';
          });
          return;
        }
      }
      throw Exception('Neuspješan odgovor servera');
    } catch (e) {
      setState(() {
        isConnected = false;
        isConnecting = false;
        statusText = 'GREŠKA PRI POVEZIVANJU';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Provjeri internet vezu ($e)')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = isConnected
        ? const Color(0xFF00E676)
        : isConnecting
            ? const Color(0xFFFFB300)
            : const Color(0xFF00A8FF);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.shield_outlined, color: Color(0xFF00A8FF)),
            SizedBox(width: 8),
            Text(
              'BUGHOST VPN',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: activeColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: activeColor.withOpacity(0.5)),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: activeColor,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _toggleConnection,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0C192E),
                    border: Border.all(color: activeColor, width: 4),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withOpacity(0.35),
                        blurRadius: 30,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isConnected ? Icons.power_settings_new : Icons.bolt,
                        size: 64,
                        color: activeColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isConnected
                            ? 'PREKINI'
                            : isConnecting
                                ? 'ČEKAJ...'
                                : 'POVEŽI SE',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'ODABERI LOKACIJU',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ...servers.map((srv) {
                final bool online = srv['online'] == true;
                final bool selected = selectedServer == srv['name'];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C192E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? const Color(0xFF00A8FF) : Colors.white10,
                    ),
                  ),
                  child: ListTile(
                    leading: Text(srv['flag'], style: const TextStyle(fontSize: 26)),
                    title: Text(
                      srv['name'],
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      online ? 'WireGuard • Nizak Ping' : 'Uskoro dostupno',
                      style: TextStyle(
                        color: online ? const Color(0xFF00E676) : Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                    trailing: online
                        ? const Icon(Icons.check_circle, color: Color(0xFF00A8FF))
                        : const Chip(
                            label: Text('USKORO', style: TextStyle(fontSize: 10)),
                            backgroundColor: Colors.white10,
                          ),
                    onTap: () {
                      if (online) {
                        setState(() => selectedServer = srv['name']);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Ova lokacija stiže uskoro!')),
                        );
                      }
                    },
                  ),
                );
              }),
              const SizedBox(height: 6),
              const Text(
                'bughosting.org • No-Logs WireGuard VPN',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
