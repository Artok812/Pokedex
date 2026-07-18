import os
import urllib.request
from concurrent.futures import ThreadPoolExecutor

def download_sprite(pokemon_id):
    url = f"https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/{pokemon_id}.png"
    dest = f"assets/images/pokemon/{pokemon_id}.png"
    if os.path.exists(dest):
        return
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=10) as response:
            with open(dest, 'wb') as f:
                f.write(response.read())
        print(f"Downloaded {pokemon_id}.png")
    except Exception as e:
        print(f"Error downloading {pokemon_id}: {e}")

def main():
    os.makedirs("assets/images/pokemon", exist_ok=True)
    ids = list(range(152, 1026))
    with ThreadPoolExecutor(max_workers=25) as executor:
        executor.map(download_sprite, ids)
    print("Sprite download complete!")

if __name__ == '__main__':
    main()
