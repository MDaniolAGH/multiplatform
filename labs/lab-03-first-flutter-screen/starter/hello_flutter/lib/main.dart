import 'package:material_ui/material_ui.dart';

// Lab 3, Exercise 1: the counter app that `flutter create` generates.
//
// Run the app first (flutter run), then work through the TODOs.
// After each change, press `r` in the terminal (hot reload) and watch the
// app update without restarting.

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // TODO 1.1: Change the title to 'Mood Tracker'.
      title: 'Flutter Demo',
      theme: ThemeData(
        // TODO 1.2: Change the seed colour, e.g. to Colors.teal.
        //           Which parts of the screen change colour?
        colorSchemeSeed: Colors.deepPurple,
      ),
      // TODO 1.1 (continued): Change this title as well.
      home: const MyHomePage(title: 'Flutter Demo Home Page'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  void _incrementCounter() {
    // setState tells Flutter that _counter changed, so build() runs again.
    // You will use it yourself in Lab 4; for now, just watch what it does.
    setState(() {
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            // TODO 1.3: Add an icon above the text, for example
            //           Icon(Icons.mood, size: 48).
            //           Then try moving it below the counter.
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ),
    );
  }
}

// TODO 1.4: Hot reload vs hot restart.
//   1. Tap the + button until the counter shows 3.
//   2. Change the text 'You have pushed the button this many times:' and
//      press `r` (hot reload). What happens to the counter?
//   3. Press `R` (hot restart). What happens to the counter now?
//   4. Write one sentence below explaining the difference:
//
//   Answer:
