import 'dart:async';
import 'package:flutter/material.dart';

void main() => runApp(const WalakApp());

const contacts = ['أحمد', 'سارة', 'محمد', 'ليان'];

class WalakApp extends StatelessWidget {
  const WalakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ولك الووو',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  final Map<String, List<String>> messages = {};

  @override
  Widget build(BuildContext context) {
    final pages = [ChatsPage(messages: messages), const CallsPage(), const ReelsPage()];
    return Scaffold(
      appBar: AppBar(title: const Text('ولك الووو')),
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat), label: 'الدردشة'),
          NavigationDestination(icon: Icon(Icons.call), label: 'المكالمات'),
          NavigationDestination(icon: Icon(Icons.movie), label: 'ريلز'),
        ],
      ),
    );
  }
}

class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key, required this.messages});
  final Map<String, List<String>> messages;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final name in contacts)
          ListTile(
            leading: CircleAvatar(child: Text(name.substring(0, 1))),
            title: Text(name),
            subtitle: const Text('اضغط لبدء الدردشة'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatRoom(
                  name: name,
                  messages: messages.putIfAbsent(name, () => []),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class ChatRoom extends StatefulWidget {
  const ChatRoom({super.key, required this.name, required this.messages});
  final String name;
  final List<String> messages;

  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final input = TextEditingController();

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    setState(() => widget.messages.add(text));
    input.clear();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final m in widget.messages)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(m),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: input,
                      onSubmitted: (_) => send(),
                      decoration: const InputDecoration(
                        hintText: 'اكتب رسالة...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(onPressed: send, icon: const Icon(Icons.send)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CallsPage extends StatelessWidget {
  const CallsPage({super.key});

  @override
  Widget build(BuildContext context) {
    void call(String name, bool video) => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CallScreen(name: name, video: video)),
        );
    return ListView(
      children: [
        for (final name in contacts)
          ListTile(
            leading: CircleAvatar(child: Text(name.substring(0, 1))),
            title: Text(name),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(onPressed: () => call(name, false), icon: const Icon(Icons.call)),
                IconButton(onPressed: () => call(name, true), icon: const Icon(Icons.videocam)),
              ],
            ),
          ),
      ],
    );
  }
}

class CallScreen extends StatefulWidget {
  const CallScreen({super.key, required this.name, required this.video});
  final String name;
  final bool video;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  int seconds = 0;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => seconds++));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.video ? Icons.videocam : Icons.person, size: 90, color: Colors.white),
            Text(widget.name, style: const TextStyle(color: Colors.white, fontSize: 28)),
            Text('مكالمة تجريبية: $seconds ثانية', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 60),
            FloatingActionButton(
              backgroundColor: Colors.red,
              onPressed: () => Navigator.pop(context),
              child: const Icon(Icons.call_end, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final liked = <int>{};

  @override
  Widget build(BuildContext context) {
    const colors = [Colors.indigo, Colors.teal, Colors.pink, Colors.orange];
    return PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: colors.length,
      itemBuilder: (_, i) => Container(
        color: colors[i],
        child: Stack(
          children: [
            Center(
              child: Text('ريل تجريبي ${i + 1}',
                  style: const TextStyle(color: Colors.white, fontSize: 28)),
            ),
            PositionedDirectional(
              end: 16,
              bottom: 32,
              child: IconButton(
                iconSize: 40,
                color: liked.contains(i) ? Colors.red : Colors.white,
                onPressed: () => setState(() => liked.contains(i) ? liked.remove(i) : liked.add(i)),
                icon: const Icon(Icons.favorite),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
