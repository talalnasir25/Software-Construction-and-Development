import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/carp_api.dart';
import '../../domain/ride.dart';
import '../../theme/app_theme.dart';
import '../app_state.dart';
import '../widgets/common.dart';

/// Finds a place while typing. Closes with the chosen [Place].
class PlaceSearchScreen extends StatefulWidget {
  const PlaceSearchScreen({super.key, required this.title});

  final String title;

  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  final _search = TextEditingController();
  Timer? _pause; // wait until the user stops typing for a moment
  List<Place>? _places;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pause?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed() {
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 250), _load);
  }

  Future<void> _load() async {
    final text = _search.text;
    List<Place>? places;
    String? error;
    try {
      places = await AppScope.read(context).api.places(text);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted || text != _search.text) return; // the user typed on: a newer answer follows
    setState(() {
      _places = places;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: SafeArea(
          child: Constrained(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.s),
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search, for example G-11 or Faisal Mosque',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        _load();
                      },
                    ),
                  ),
                  onChanged: (_) => _typed(),
                ),
              ),
              Expanded(child: _results()),
            ]),
          ),
        ),
      );

  Widget _results() {
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final places = _places;
    if (places == null) return const LoadingView();
    if (places.isEmpty) {
      return const EmptyView(
        icon: Icons.wrong_location_outlined,
        title: "We don't know this place",
        message: 'Try its sector, for example F-7, or a well-known place nearby.',
      );
    }
    return ListView.builder(
      itemCount: places.length,
      itemBuilder: (context, index) {
        final place = places[index];
        return ListTile(
          leading: const Icon(Icons.location_on_outlined),
          title: Text(place.name),
          subtitle: Text('${place.area}, ${place.city}'),
          onTap: () => Navigator.of(context).pop(place),
        );
      },
    );
  }
}
