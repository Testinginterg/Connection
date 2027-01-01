// Locally drawn avatars. No name, personal data or external resource is embedded in the SVG.
window.connectionAvatar = function(c) {
  let seed = 317;
  for (const ch of String(c.id) + String(c.name)) seed = (Math.imul(seed, 33) ^ ch.charCodeAt(0)) >>> 0;
  const pick = a => { seed = (Math.imul(seed,1664525)+1013904223)>>>0;return a[(seed>>>8)%a.length]; };
  const [sky, sea, tee] = pick([
    ['#f99b78','#763875','#165257'],['#ad98ed','#5062ad','#fb904c'],['#64d1bd','#138286','#26314b'],
    ['#f7b67a','#da5987','#4263a1'],['#ff8e94','#72459f','#ffc35e'],['#60b2e7','#4b53be','#99404a']]);
  const [skin,shade,lip] = pick([['#c17b55','#8f4936','#7e3634'],['#f4ba92','#ce7960','#aa494e'],
    ['#915337','#5d3129','#62232a'],['#e69c6d','#ae6144','#993c42'],['#ffcfac','#ce826a','#b35a56']]);
  const hair = pick(['#311e25','#241c25','#594035','#733c27','#202131','#95603b']);
  const long = c.appearance==='f' || c.appearance!=='m' && pick([true,false]);
  const curls = pick([true,false,false]);
  const earrings = long && pick([true,false]);
  const rad = long ? 6 : 3;
  const main = [
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 360 450" width="540" height="675">',
    '<defs><linearGradient id="s" x2="0" y2="1"><stop stop-color="'+sky+'"/><stop offset="1" stop-color="'+sea+'"/></linearGradient></defs>',
    '<rect width="360" height="450" fill="url(#s)"/><circle cx="274" cy="112" r="76" fill="#ffeab1" opacity=".69"/>',
    '<path fill="#fff" opacity=".28" d="M0 111h114l-24-6-42-1-13-4H0zm197 27h163v-6h-53l-27-4-58 4z"/>',
    '<path fill="'+sea+'" opacity=".7" d="M0 256h360v194H0zm6 0v-41h21v-24h13v-29h5v27h17v65zm272-5v-43h26v-23h35v41h21v37z"/>',
    '<path fill="#fff" opacity=".38" d="M0 263h140v3H0zm203 10h135v2H203zm-150 15h185v3H53z"/>',
    '<g fill="#211731" opacity=".46"><path d="M4 311Q55 209 42 92Q70 214 23 322ZM46 103Q5 68-29 116Q9 93 46 103ZM43 99Q42 40-14 44Q17 52 43 99ZM41 101Q62 27 109 40Q81 45 41 101ZM42 98Q106 54 134 111Q108 90 42 98ZM45 98Q97 102 90 159Q80 127 45 98ZM41 99Q4 121 13 162Q22 118 41 99Z"/></g>',
    '<g transform="rotate('+pick([-6,-3,1,4,6])+' 180 204)">',
    long ? '<path fill="'+hair+'" d="M92 172C88 42 266 39 269 167Q269 237 297 292Q275 328 168 308Q77 323 62 268Q94 237 92 172Z"/>' : '',
    '<path fill="'+tee+'" d="M-16 470L17 358Q29 317 91 299L158 278H211L276 300Q328 318 343 358L391 470Z"/>',
    '<path fill="'+skin+'" d="M146 224L142 274L113 291Q180 365 247 291L218 274L214 220Z"/>',
    '<path fill="'+shade+'" d="M145 238L215 226L217 255Q184 282 144 264Z"/>',
    '<path d="M109 295Q179 376 250 295" fill="none" stroke="#fff" opacity=".45" stroke-width="4"/>',
    '<path fill="'+skin+'" d="M107 167C73 144 78 220 115 210ZM251 164C284 143 282 214 246 209Z"/>',
    '<path fill="'+skin+'" d="M105 155C106 52 255 49 255 155L249 210Q241 240 198 258Q179 264 161 258Q116 241 111 205Z"/>',
    '<path fill="'+shade+'" opacity=".53" d="M110 145Q107 226 169 259Q121 243 111 206Z"/>',
    '<path fill="'+hair+'" d="'+(long ?
      'M98 195C80 82 141 57 196 75C257 68 284 130 253 198Q249 155 221 137Q191 118 188 101Q169 146 108 159Z':
      'M104 184Q103 139 87 126Q90 87 122 90Q154 53 214 76L238 67L235 84Q282 82 255 180L243 140Q229 135 229 120Q177 145 122 125L108 185Z')+'"/>',
    curls ? '<g fill="'+hair+'">'+Array.from({length:9},(_,i)=>'<circle cx="'+(109+18*i)+'" cy="'+(131-37*Math.sin(i*Math.PI/8))+'" r="'+pick([21,24,26])+'"/>').join('')+'</g>' : '',
    '<g stroke="#322433" stroke-linecap="round" fill="none"><path d="M127 166q15-9 31-2m41 0q17-7 31 2" stroke-width="5"/><path d="M130 180q13-9 27-1m44 0q13-8 26 1" stroke-width="3"/></g>',
    '<g fill="#291d2a"><ellipse cx="145" cy="181" rx="4.5" ry="6"/><ellipse cx="213" cy="181" rx="4.5" ry="6"/></g>',
    '<path fill="none" stroke="'+shade+'" stroke-width="3" stroke-linecap="round" d="M179 182l-7 23 12 2"/>',
    '<path fill="'+lip+'" d="M154 220Q177 229 207 219Q182 '+(236+rad*2)+' 154 220Z"/><path d="M158 222Q180 228 202 221Q180 235 158 222Z" fill="#fff3e5"/>',
    earrings ? '<g fill="none" stroke="#ffe7a2" stroke-width="4"><ellipse cx="98" cy="217" rx="8" ry="14"/><ellipse cx="261" cy="217" rx="8" ry="14"/></g>':'',
    '</g></svg>'
  ].join('');
  return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(main);
};