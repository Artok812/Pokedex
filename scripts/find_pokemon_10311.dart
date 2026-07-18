import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final res = await http.get(Uri.parse('https://pokeapi.co/api/v2/pokemon/10311'));
  if (res.statusCode == 200) {
    final data = jsonDecode(res.body);
    print('Name: ${data['name']}');
    print('sprites.front_default: ${data['sprites']['front_default']}');
    print('sprites.other.official-artwork.front_default: ${data['sprites']['other']['official-artwork']['front_default']}');
    print('sprites.other.home.front_default: ${data['sprites']['other']['home']['front_default']}');
  } else {
    print('Failed to fetch: ${res.statusCode}');
  }
}
