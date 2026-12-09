// Exports game data and effect code from web/index.html for the Godot app.
// Usage: node tools/export-godot-data.js   (needs `npm i acorn` somewhere on NODE_PATH)
// Writes godot/data/game_data.json and godot/scripts/generated_fx.gd.
const fs = require('fs'), path = require('path');
const acorn = require(process.env.ACORN || 'acorn');
const root = path.join(__dirname, '..');
const html = fs.readFileSync(path.join(root, 'web/index.html'), 'utf8');
const src = html.split('<script>')[1].split('</script>')[0];
const ast = acorn.parse(src, { ecmaVersion: 2022 });

const WANT = ['STAT', 'CARDS', 'UP', 'CHARMS', 'STARTER', 'STARTER2', 'STARTER3', 'STARTER4', 'FOES', 'QUIPS', 'STORY',
  'KWS', 'FIGHTS', 'FIGHTS2', 'FIGHTS3', 'FIGHTS4', 'BIOMES', 'EVENTS', 'TUTDECK', 'TUT', 'ART', 'SPRITES', 'ROWS', 'COLS', 'SCALE', 'FOE_HP', 'FOE_ATK', 'CH_HP'];
const decl = {};
const top = ast.body.flatMap(s => s.type === 'BlockStatement' ? s.body : [s]);
for (const st of top) if (st.type === 'VariableDeclaration') for (const d of st.declarations) if (WANT.includes(d.id.name)) decl[d.id.name] = d.init;

// ---------- JS -> GDScript transpiler for the small effect vocabulary ----------
const CALLS = { hit: 'g.hit', apply: 'g.apply', gainBlock: 'g.gain_block', draw: 'g.draw', heal: 'g.heal', alive: 'g.alive',
  packB: 'g.pack_b', gainRandom: 'g.gain_random', upRandom: 'g.up_random', randomCharm: 'g.random_charm', gainCharm: 'g.gain_charm',
  rnd: 'g.rnd', fx: 'g.fx', damage: 'g.damage', S: 'g.st' };
const GLOBALS = { P: 'g.P', R: 'g.R', B: 'g.B' };
const PROPS = { max: 'max_hp', endNow: 'end_now', lastCharm: 'last_charm', lastGain: 'last_gain', lastUp: 'last_up' };
let params = {};
function ex(n) {
  switch (n.type) {
    case 'Literal': return typeof n.value === 'string' ? JSON.stringify(n.value) : n.value === null ? 'null' : String(n.raw);
    case 'Identifier': if (params[n.name]) return params[n.name]; if (GLOBALS[n.name]) return GLOBALS[n.name]; return n.name;
    case 'BinaryExpression': { const op = { '===': '==', '!==': '!=' }[n.operator] || n.operator; if (op === '/') return `(${ex(n.left)} / float(${ex(n.right)}))`; return `(${ex(n.left)} ${op} ${ex(n.right)})`; }
    case 'LogicalExpression': return `(${ex(n.left)} ${n.operator === '&&' ? 'and' : 'or'} ${ex(n.right)})`;
    case 'UnaryExpression': if (n.operator === '!') return `(not ${ex(n.argument)})`; if (n.operator === '-') return `(-${ex(n.argument)})`; throw new Error('unary ' + n.operator);
    case 'ConditionalExpression': return `(${ex(n.consequent)} if ${ex(n.test)} else ${ex(n.alternate)})`;
    case 'MemberExpression': {
      if (n.computed) return `${ex(n.object)}[${ex(n.property)}]`;
      const p = n.property.name;
      if (p === 'length') return `${ex(n.object)}.size()`;
      if (n.object.type === 'Identifier' && params[n.object.name] === 'x') return `x["${p}"]`;
      return `${ex(n.object)}.${PROPS[p] || p}`;
    }
    case 'CallExpression': {
      const c = n.callee;
      if (c.type === 'MemberExpression' && c.object.name === 'Math') {
        const f = { max: 'max', min: 'min', floor: 'floori', round: 'roundi' }[c.property.name];
        return `${f}(${n.arguments.map(ex).join(', ')})`;
      }
      if (c.type === 'MemberExpression' && c.property.name === 'push') return `${ex(c.object)}.append(${n.arguments.map(ex).join(', ')})`;
      if (c.type === 'Identifier' && CALLS[c.name]) return `${CALLS[c.name]}(${n.arguments.map(ex).join(', ')})`;
      throw new Error('call ' + src.slice(n.start, n.end));
    }
    case 'AssignmentExpression': return `${ex(n.left)} ${n.operator} ${ex(n.right)}`;
    default: throw new Error('expr ' + n.type + ': ' + src.slice(n.start, n.end));
  }
}
function stmts(list, ind) { const out = []; for (const s of list) out.push(...stmt(s, ind)); return out.length ? out : [ind + 'pass']; }
function stmt(s, ind) {
  switch (s.type) {
    case 'ExpressionStatement': {
      const e = s.expression;
      // alive().forEach(t=>...)  ->  for t in g.alive():
      if (e.type === 'CallExpression' && e.callee.type === 'MemberExpression' && e.callee.property.name === 'forEach') {
        const fn = e.arguments[0], v = fn.params[0].name; const saved = params[v]; params[v] = v;
        const body = fn.body.type === 'BlockStatement' ? stmts(fn.body.body, ind + '\t') : [ind + '\t' + ex(fn.body)];
        if (saved === undefined) delete params[v]; else params[v] = saved;
        return [`${ind}for ${v} in ${ex(e.callee.object)}:`, ...body];
      }
      return [ind + ex(e)];
    }
    case 'BlockStatement': return stmts(s.body, ind);
    case 'VariableDeclaration': return s.declarations.map(d => { params[d.id.name] = d.id.name; return `${ind}var ${d.id.name} = ${ex(d.init)}`; });
    case 'IfStatement': {
      const o = [`${ind}if ${ex(s.test)}:`, ...(s.consequent.type === 'BlockStatement' ? stmts(s.consequent.body, ind + '\t') : stmt(s.consequent, ind + '\t'))];
      if (s.alternate) o.push(`${ind}else:`, ...(s.alternate.type === 'BlockStatement' ? stmts(s.alternate.body, ind + '\t') : stmt(s.alternate, ind + '\t')));
      return o;
    }
    case 'BreakStatement': return [ind + 'break'];
    case 'ReturnStatement': return [ind + 'return ' + (s.argument ? ex(s.argument) : '""')];
    case 'ForStatement': {
      // for(let i=0;i<N;i++)
      const v = s.init.declarations[0].id.name; params[v] = v;
      return [`${ind}for ${v} in range(${ex(s.test.right)}):`, ...stmt(s.body, ind + '\t')];
    }
    default: throw new Error('stmt ' + s.type + ': ' + src.slice(s.start, s.end));
  }
}
function fnBody(fn, names) {
  params = {}; fn.params.forEach((p, i) => params[p.name] = names[i]);
  if (fn.body.type === 'BlockStatement') return stmts(fn.body.body, '\t\t\t');
  // expression body: an event option may return 'remove'
  if (fn.body.type === 'Literal') return ['\t\t\treturn ' + JSON.stringify(fn.body.value)];
  return stmt({ type: 'ExpressionStatement', expression: fn.body }, '\t\t\t');
}

// ---------- plain data ----------
function val(n) {
  switch (n.type) {
    case 'Literal': return n.value;
    case 'ArrayExpression': return n.elements.filter(e => !e.type.includes('Function')).map(val);
    case 'ArrowFunctionExpression': return null;
    case 'ObjectExpression': { const o = {}; for (const p of n.properties) { const k = p.key.type === 'Identifier' ? p.key.name : p.key.value; o[k] = p.value.type.includes('Function') ? true : val(p.value); } return o; }
    case 'Identifier': if (decl[n.name]) return val(decl[n.name]); throw new Error('ident ' + n.name);
    case 'UnaryExpression': if (n.operator === '-') return -val(n.argument); break;
    case 'TemplateLiteral': if (!n.expressions.length) return n.quasis[0].value.cooked; break;
    case 'NewExpression': if (n.callee.name === 'Set') return val(n.arguments[0]); break;
  }
  throw new Error('val ' + n.type + ': ' + src.slice(n.start, n.end));
}
const data = {};
for (const k of WANT) if (decl[k]) data[k] = val(decl[k]);

// ---------- effect functions ----------
const cardFx = [], eventFx = [];
const fnOf = (obj, key) => obj.properties.find(p => (p.key.name || p.key.value) === key);
for (const p of decl.CARDS.properties) { const f = fnOf(p.value, 'f'); if (f) cardFx.push([p.key.value || p.key.name, fnBody(f.value, ['e', 'x'])]); }
for (const p of decl.UP.properties) { const f = fnOf(p.value, 'f'); if (f) cardFx.push([(p.key.value || p.key.name) + '+', fnBody(f.value, ['e', 'x'])]); }
decl.EVENTS.elements.forEach((ev, i) => fnOf(ev, 'o').value.elements.forEach((o, k) => eventFx.push([`${i}:${k}`, fnBody(o.elements[1], [])])));

let gd = `# GENERATED by tools/export-godot-data.js from web/index.html. Do not edit by hand.
extends RefCounted
class_name GeneratedFx

# Runs a card's effect. g is the Battle, e the target (or null), x = {"first": bool, "pack": bool}.
static func card(id: String, g, e, x: Dictionary) -> void:
\tmatch id:
`;
for (const [id, body] of cardFx) gd += `\t\t${JSON.stringify(id)}:\n${body.join('\n')}\n`;
gd += `\t\t_:\n\t\t\tif id.ends_with("+"):\n\t\t\t\tcard(id.trim_suffix("+"), g, e, x)  # upgrade only changed cost or text\n\t\t\telse:\n\t\t\t\tpush_warning("no effect for card " + id)

# Runs an encounter option. Returns "remove" when the player must pick a card to remove.
static func event(key: String, g) -> String:
\tmatch key:
`;
for (const [id, body] of eventFx) gd += `\t\t${JSON.stringify(id)}:\n${body.join('\n')}\n`;
gd += `\treturn ""\n`;

fs.mkdirSync(path.join(root, 'godot/data'), { recursive: true });
fs.mkdirSync(path.join(root, 'godot/scripts'), { recursive: true });
fs.writeFileSync(path.join(root, 'godot/data/game_data.json'), JSON.stringify(data, null, 1));
fs.writeFileSync(path.join(root, 'godot/scripts/generated_fx.gd'), gd);
console.log(`cards ${Object.keys(data.CARDS).length}, upgrades ${Object.keys(data.UP).length}, card fx ${cardFx.length}, event fx ${eventFx.length}, foes ${Object.keys(data.FOES).length}`);
