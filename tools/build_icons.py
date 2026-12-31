"""Writes the original white line/solid icon set as SVG."""
import os,sys
O=sys.argv[1]; S='fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"'; F='fill="#fff"'
I={
'heroes':f'<circle cx="32" cy="20" r="10" {F}/><path d="M12 56c0-13 8-21 20-21s20 8 20 21z" {F}/>',
'modes':f'<path d="M32 6l22 13v26L32 58 10 45V19z" {S}/><path d="M32 22l9 5v10l-9 5-9-5V27z" {F}/>',
'missions':f'<rect x="12" y="10" width="40" height="46" rx="6" {S}/><path d="M21 27l5 5 8-9M21 44l5 5 8-9M41 30h3M41 46h3" {S}/>',
'inventory':f'<path d="M10 24h44v28a5 5 0 0 1-5 5H15a5 5 0 0 1-5-5zM20 24V15a7 7 0 0 1 7-7h10a7 7 0 0 1 7 7v9M10 38h16M38 38h16" {S}/><rect x="26" y="33" width="12" height="11" rx="3" {F}/>',
'settings':'<path fill="#fff" fill-rule="evenodd" d="M27 5h10l2 8 5 2 7-4 7 7-4 7 2 5 8 2v10l-8 2-2 5 4 7-7 7-7-4-5 2-2 8H27l-2-8-5-2-7 4-7-7 4-7-2-5-8-2V32l8-2 2-5-4-7 7-7 7 4 5-2zM32 26a11 11 0 1 0 0 22 11 11 0 0 0 0-22z" transform="translate(1.500 -1.500) scale(.95)"/>',
'bell':f'<path d="M32 8c-10 0-16 7-16 17 0 14-6 16-6 20h44c0-4-6-6-6-20 0-10-6-17-16-17z" {F}/><path d="M25 51a7 7 0 0 0 14 0z" {F}/>',
'friends':f'<circle cx="23" cy="22" r="9" {F}/><path d="M6 53c0-12 7-18 17-18s17 6 17 18z" {F}/><path d="M40 14a9 9 0 0 1 0 17M46 36c8 2 12 8 12 17" {S}/>',
'news':f'<path d="M8 12h38v36a6 6 0 0 0 6 6H14a6 6 0 0 1-6-6zM46 24h10v24a6 6 0 0 1-6 6" {S}/><path d="M17 23h20M17 33h20M17 43h12" {S}/>',
'play':f'<path d="M16 8l40 24-40 24z" {F}/>',
'target':f'<circle cx="32" cy="32" r="21" {S}/><circle cx="32" cy="32" r="7" {F}/><path d="M32 4v12M32 48v12M4 32h12M48 32h12" {S}/>',
'back':f'<path d="M40 10L18 32l22 22" {S} />','close':f'<path d="M14 14l36 36M50 14L14 50" {S}/>',
'pause':f'<rect x="15" y="10" width="12" height="44" rx="3" {F}/><rect x="37" y="10" width="12" height="44" rx="3" {F}/>',
'attack':f'<circle cx="39" cy="26" r="17" {F}/><path d="M8 56l12-12M6 42l8-8M22 58l8-8" {S}/><circle cx="45" cy="20" r="5" fill="#000" fill-opacity=".45"/>',
'jump':f'<path d="M32 6l20 22H40v14H24V28H12z" {F}/><path d="M16 54h32" {S}/>',
'crouch':f'<path d="M32 46L12 26h12V10h16v16h12z" {F}/><path d="M12 56h40" {S}/>',
'recharge':f'<path d="M52 32a20 20 0 1 1-6-14" {S}/><path d="M52 6v16H36z" {F}/>',
'camera':f'<path d="M6 32c7-12 16-17 26-17s19 5 26 17c-7 12-16 17-26 17S13 44 6 32z" {S}/><circle cx="32" cy="32" r="8" {F}/>',
'sprint':f'<path d="M10 12l20 20-20 20M32 12l20 20-20 20" {S}/>',
'lock':f'<rect x="12" y="28" width="40" height="28" rx="6" {F}/><path d="M20 28v-8a12 12 0 0 1 24 0v8" {S}/>',
'dash':f'<path d="M34 4c4 12 16 18 16 34a18 18 0 0 1-36 0c0-8 5-12 7-18 4 2 6 5 6 9 5-6 8-14 7-25z" {F}/>',
'ricochet':f'<circle cx="46" cy="16" r="9" {F}/><path d="M6 20l16 30 14-24" {S}/>',
'ghost':'<path fill="#fff" fill-rule="evenodd" d="M32 6c12 0 20 9 20 21v31l-7-6-6 6-7-6-7 6-6-6-7 6V27C12 15 20 6 32 6zM24 24a4 5 0 1 0 .01 0zM40 24a4 5 0 1 0 .01 0z"/>',
'bits':f'<path d="M32 4l22 14v28L32 60 10 46V18z" {F}/><path d="M23 22l9 20 9-20" fill="none" stroke="#06140b" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"/>',
'inspect':f'<circle cx="27" cy="27" r="17" {S}/><path d="M40 40l16 16" {S}/>',
'home':f'<path d="M6 32L32 9l26 23h-8v23H38V40H26v15H14V32z" {F}/>',
'fist':f'<path d="M14 26c0-4 6-4 6 0 0-5 8-5 8 0 0-5 8-5 8 0 0-4 8-4 8 1v6l5 2c5 2 5 8 1 12l-8 10H24C16 57 14 50 14 42z" {F}/>',
}
os.makedirs(O,exist_ok=True)
for k,v in I.items(): open(f'{O}/{k}.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64">{v}</svg>')
