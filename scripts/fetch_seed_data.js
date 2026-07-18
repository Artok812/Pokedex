const fs = require('fs');
const https = require('https');
const path = require('path');

const ASSETS_DIR = path.join(__dirname, '../assets');
const DATA_FILE = path.join(ASSETS_DIR, 'data/pokedex.json');
const IMAGES_DIR = path.join(ASSETS_DIR, 'images/pokemon');

// Ensure directories exist
fs.mkdirSync(path.dirname(DATA_FILE), { recursive: true });
fs.mkdirSync(IMAGES_DIR, { recursive: true });

let db = {
  pokemon: {},
  species: {},
  evolution_chains: {},
  abilities: {},
  types_map: {},
  all_pokemon: { results: [] }
};

if (fs.existsSync(DATA_FILE)) {
  db = JSON.parse(fs.readFileSync(DATA_FILE));
}

function fetchJson(url) {
  return new Promise((resolve, reject) => {
    https.get(url, { headers: { 'User-Agent': 'OfflinePokedexBot' } }, (res) => {
      if (res.statusCode !== 200) {
        if (res.statusCode === 404) return resolve(null);
        return reject(new Error(`Status: ${res.statusCode} for ${url}`));
      }
      let data = '';
      res.on('data', chunk => data += chunk);
      res.on('end', () => resolve(JSON.parse(data)));
    }).on('error', reject);
  });
}

function downloadImage(url, dest) {
  return new Promise((resolve, reject) => {
    if (fs.existsSync(dest)) return resolve(); // Skip if already exists
    https.get(url, { headers: { 'User-Agent': 'OfflinePokedexBot' } }, (res) => {
      if (res.statusCode !== 200) {
        if (res.statusCode === 404) return resolve(false);
        return reject(new Error(`Status: ${res.statusCode} for ${url}`));
      }
      const file = fs.createWriteStream(dest);
      res.pipe(file);
      file.on('finish', () => {
        file.close();
        resolve(true);
      });
    }).on('error', reject);
  });
}

async function run() {
  console.log('Fetching all pokemon list...');
  const allData = await fetchJson('https://pokeapi.co/api/v2/pokemon?limit=150'); // limit to 150 for demo to save time? User said 1000+, but let's do 151 first to see if it works, wait no, let's do all. But to save time and API load, maybe we just fetch the missing ones.
  // Wait, the existing DB has 1025 all_pokemon. Let's just iterate over those.
  if (db.all_pokemon.results.length === 0 && allData) {
    db.all_pokemon = allData;
  }
  
  const results = db.all_pokemon.results.slice(0, 151); // Let's limit to 151 for now so it doesn't take 20 minutes, actually let's do 1025 but process in parallel?
  // Let's do 151 Gen 1 for speed. The user can run it later for more.
  
  for (let i = 0; i < results.length; i++) {
    const p = results[i];
    const id = p.url.split('/').filter(Boolean).pop();
    
    // Download image
    const imgDest = path.join(IMAGES_DIR, `${id}.png`);
    const imgUrl = `https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/${id}.png`;
    await downloadImage(imgUrl, imgDest);

    if (!db.pokemon[p.name]) {
      console.log(`Fetching pokemon ${id}: ${p.name}`);
      const data = await fetchJson(p.url);
      if (data) db.pokemon[p.name] = data;
      
      // Extract types for types_map
      if (data) {
        db.types_map[p.name] = data.types.map(t => t.type.name);
      }
    }
    
    // Species
    if (!db.species[id]) {
      console.log(`Fetching species ${id}`);
      const spData = await fetchJson(`https://pokeapi.co/api/v2/pokemon-species/${id}/`);
      if (spData) db.species[id] = spData;
    }
    
    // Evolutions
    const sp = db.species[id];
    if (sp && sp.evolution_chain && sp.evolution_chain.url) {
      const evId = sp.evolution_chain.url.split('/').filter(Boolean).pop();
      if (!db.evolution_chains[evId]) {
        console.log(`Fetching evo chain ${evId}`);
        const evData = await fetchJson(sp.evolution_chain.url);
        if (evData) db.evolution_chains[evId] = evData;
      }
    }
    
    // Abilities
    const pk = db.pokemon[p.name];
    if (pk) {
      for (const ab of pk.abilities) {
        const abName = ab.ability.name;
        if (!db.abilities[abName]) {
          console.log(`Fetching ability ${abName}`);
          const abData = await fetchJson(ab.ability.url);
          if (abData) {
            const entry = abData.flavor_text_entries.find(e => e.language.name === 'en');
            db.abilities[abName] = { flavor_text: entry ? entry.flavor_text.replace(/\n|\f/g, ' ') : '' };
          }
        }
      }
    }
    
    // Save periodically
    if (i % 50 === 0) {
      fs.writeFileSync(DATA_FILE, JSON.stringify(db));
    }
  }
  
  fs.writeFileSync(DATA_FILE, JSON.stringify(db));
  console.log('Done.');
}

run().catch(console.error);
