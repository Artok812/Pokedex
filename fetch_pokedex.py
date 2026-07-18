import json
import os
import urllib.request
import urllib.error
from concurrent.futures import ThreadPoolExecutor

BASE_URL = 'https://pokeapi.co/api/v2'

def fetch(url):
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req) as response:
            return json.loads(response.read().decode('utf-8'))
    except Exception as e:
        print(f"Error fetching {url}: {e}")
        return None

def main():
    print("Starting data fetch...")
    os.makedirs('assets/data', exist_ok=True)
    
    db = {
        'pokemon': {},
        'species': {},
        'evolution_chains': {},
        'abilities': {},
        'types_map': {}
    }
    
    print("Fetching types...")
    with ThreadPoolExecutor(max_workers=10) as executor:
        type_urls = [f"{BASE_URL}/type/{i}" for i in range(1, 19)]
        results = executor.map(fetch, type_urls)
        for type_data in results:
            if type_data:
                t_name = type_data['name']
                for p in type_data['pokemon']:
                    p_name = p['pokemon']['name']
                    if p_name not in db['types_map']:
                        db['types_map'][p_name] = []
                    db['types_map'][p_name].append(t_name)
                    
    MAX_POKEMON = 386 # Gen 1-3 to keep it small enough for mobile but usable
    print(f"Fetching details for first {MAX_POKEMON} Pokemon...")
    
    pokemon_urls = [f"{BASE_URL}/pokemon/{i}" for i in range(1, MAX_POKEMON + 1)]
    species_urls = [f"{BASE_URL}/pokemon-species/{i}" for i in range(1, MAX_POKEMON + 1)]
    
    with ThreadPoolExecutor(max_workers=20) as executor:
        print("Running pokemon tasks...")
        pokemons = list(executor.map(fetch, pokemon_urls))
        
        print("Running species tasks...")
        species = list(executor.map(fetch, species_urls))
        
    chain_urls = set()
    
    for p in pokemons:
        if p:
            db['pokemon'][p['id']] = p
            db['pokemon'][p['name']] = p
            # Also get ability names
            for a in p['abilities']:
                db['abilities'][a['ability']['name']] = None
            
    for s in species:
        if s:
            db['species'][s['id']] = s
            if s.get('evolution_chain'):
                chain_urls.add(s['evolution_chain']['url'])
                
    print(f"Fetching {len(chain_urls)} evolution chains...")
    with ThreadPoolExecutor(max_workers=20) as executor:
        chains = list(executor.map(fetch, list(chain_urls)))
        for c in chains:
            if c:
                # url is like https://pokeapi.co/api/v2/evolution-chain/1/
                db['evolution_chains'][c['id']] = c
                
    print(f"Fetching {len(db['abilities'])} abilities...")
    ability_urls = [f"{BASE_URL}/ability/{a}" for a in db['abilities'].keys()]
    with ThreadPoolExecutor(max_workers=20) as executor:
        abilities_data = list(executor.map(fetch, ability_urls))
        for a in abilities_data:
            if a:
                # Find English flavor text
                flavor_text = 'No description available.'
                for entry in a.get('flavor_text_entries', []):
                    if entry['language']['name'] == 'en':
                        flavor_text = entry['flavor_text'].replace('\\n', ' ').replace('\\f', ' ').replace('\\r', ' ').replace('\n', ' ')
                        break
                db['abilities'][a['name']] = {'flavor_text': flavor_text}
                
    # Also fetch the pokemon list to limit=1025
    print("Fetching pokemon list limit=1025...")
    all_p = fetch(f"{BASE_URL}/pokemon?limit=1025&offset=0")
    if all_p:
        db['all_pokemon'] = all_p
                
    print("Saving to pokedex.json...")
    with open('assets/data/pokedex.json', 'w', encoding='utf-8') as f:
        json.dump(db, f)
        
    print("Done!")

if __name__ == '__main__':
    main()
