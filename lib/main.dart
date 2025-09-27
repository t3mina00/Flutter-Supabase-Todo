import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => MyAppState(),
      child: MaterialApp(
        title: 'Todo App',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        ),
        home: MyHomePage(),
      ),
    );
  }
}

class MyAppState extends ChangeNotifier {
  List<Map<String, dynamic>> todos = [];

  void updateTodos(data) {
    todos = data;
    notifyListeners();
  }

  Future<void> addTodo(String text) async {
    // Insert to Supabase's table
    final inserted = await Supabase.instance.client
        .from('Tasks')
        .insert({'task': text})
        .select()
        .single();

    // Update state
    todos.add(Map<String, dynamic>.from(inserted));
    notifyListeners();
  }

  Future<void> deleteTodo(idx) async {
    // Delete from Supabase's table
    await Supabase.instance.client
    .from('Tasks')
    .delete()
    .eq('id', idx);

    // Update state
    todos.removeWhere((todo) => todo['id'] == idx);
    notifyListeners();
  }

  Future<void> editTodo(idx, text) async {
    // Update Supabase's data
    await Supabase.instance.client
    .from('Tasks')
    .upsert({'id': idx, 'task': text})
    .select();

    // Update state
    final index = todos.indexWhere((todo) => todo['id'] == idx);
    if (index != -1) {
      todos[index]['task'] = text;
      notifyListeners();
    }
  }
}

class MyHomePage extends StatefulWidget {
  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  var selectedIndex = 0;
  @override
  Widget build(BuildContext context) {
    Widget page;
      switch (selectedIndex) {
        case 0:
          page = GeneratorPage();
          break;
        case 1:
          page = TodolistPage();
          break;
        default:
          throw UnimplementedError('no widget for $selectedIndex');
      }
    return LayoutBuilder(
      builder: (context, constrains) {
        return Scaffold(
          body: Row(
            children: [
              SafeArea(
                child: NavigationRail(
                  extended: constrains.maxWidth >= 600,
                  destinations: [
                    NavigationRailDestination(
                      icon: Icon(Icons.home),
                      label: Text('Home'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.task),
                      label: Text('Tasks'),
                    ),
                  ],
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (value) {
                    setState(() {
                      selectedIndex = value;
                    });
                  },
                ),
              ),
              Expanded(
                child: Container(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: page,
                ),
              ),
            ],
          ),
        );
      }
    );
  }
}

class GeneratorPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();
    var _controller = TextEditingController();

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              labelText: "Enter your task..."
            ),
          ),
          SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () {
              appState.addTodo(_controller.text);
              _controller.clear();
            },
            icon: Icon(Icons.add),
            label: Text('Add'),
          ),
        ],
      ),
    );
  }
}

class TodolistPage extends StatefulWidget {
  @override
  State<TodolistPage> createState() => _TodolistPageState();
}

class _TodolistPageState extends State<TodolistPage> {
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _fetchTasks();
  }

  Future<void> _fetchTasks() async {
    final response = await Supabase.instance.client.from('Tasks').select();
    final data = List<Map<String, dynamic>>.from(response);
    context.read<MyAppState>().updateTodos(data);
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<MyAppState>();
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (appState.todos.isEmpty) {
      return const Center(child: Text('No tasks yet.'));
    }

    return ListView.builder(
      itemCount: appState.todos.length,
      itemBuilder: (context, index) {
        final todo = appState.todos[index];
        final id = todo['id']; 

        return ListTile(
          leading: Icon(Icons.task),
          title: Text(todo['task'] ?? ''),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: () {
                  showDialog(
                    context: context, 
                    builder: (BuildContext context) {
                      return EditAlertDialog(idx: index, id: id);
                    }
                  );
                },
                child: Text("edit")
              ),
              SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  appState.deleteTodo(id);
                }, 
                child: Text("delete")
              )
            ],
          ),
        );
      },
    );
  }
}

class EditAlertDialog extends StatelessWidget {
  const EditAlertDialog({
    super.key,
    required this.idx,
    required this.id,
  });

  final int idx;
  final int id;

  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();
    var controller = TextEditingController(text: appState.todos[idx]["task"]);

    return AlertDialog(
      title: Text("Edit task"),
      content: TextField(
        controller: controller,
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          }, 
          child: Text("Cancel")
        ),
        TextButton(
          onPressed: () {
            appState.editTodo(id, controller.text);
            Navigator.pop(context);
          }, 
          child: Text("Save")
        )
      ]
    );
  }
}
