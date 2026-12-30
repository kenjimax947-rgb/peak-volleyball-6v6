// Bake the actual match IK, mesh and UV print to a local staging directory.
// The optional canvas module is used only for rebuilding the Blender project.
const fs = require('node:fs'), path = require('node:path');
const staging = path.resolve(__dirname, '../../.volley-tools', 'rig');
const { createCanvas } = require(require.resolve('@napi-rs/canvas', {paths:[__dirname,staging]}));
const { bundle } = require('../build.cjs');
const api = Function('document','matchMedia','innerWidth','innerHeight','return ' +
  bundle('return {Ba,Ou,Kt,Be,at,buildAthleteBody,paintAthleteKit,nl,athleteWidth,athleteSkin};'))(
    { createElement(tag) {
      if(tag!=='canvas') throw Error(tag);
      return createCanvas(1,1);
    } }, () => ({matches:false}), 1280, 720);
const {Ba,Ou,Kt,Be,at,buildAthleteBody,paintAthleteKit,nl,athleteWidth,athleteSkin} = api;
fs.mkdirSync(staging,{recursive:true});
function actor(id) {
  const number=nl[id], rig=Object.assign(Object.create(Ba.prototype),{
    bones:Array.from({length:15},()=>new Kt()),mesh:new Be(),index:id,palm:at(),regular:null,
  });
  rig.mesh.material={ uniforms:{curl:{value:0},blink:{value:0}} };
  const width=athleteWidth[id];
  const geo=buildAthleteBody(id);
  const capture=(p, time) => {
    rig.pose(Object.assign(Ou(id), {rosterId:id},p),time);
    return {
      m:rig.bones.map(b=>b.elements.map(n=>+n.toFixed(7))),
      blink:rig.mesh.material.uniforms.blink.value,
      curl:rig.mesh.material.uniforms.curl.value,
    };
  };
  const moves=[['dig','serve'],['set','dig'],['block','dive'],['spike','tip']][id];
  const frames=[capture({},.72+id*.53)];
  for (let i=1; i<=132; i++){
    const take=+(i>66), action=moves[take], t=(i-27-take*66)/30;
    const focus=Math.max(0, Math.min(1, (t+.8)*3, (.94-t)*2.8));
    const look={dig:-.14,set:.33,block:.165,dive:-.13,spike:.215,tip:.226,serve:.204}[action]*focus;
    const w=action==='spike'||action==='serve'||action==='tip';
    frames.push(capture({action,anim:t,look,head:(w?-.23:.13)*focus},.72+id*.53+i/30));
  }
  const jersey=paintAthleteKit(0, number);
  fs.writeFileSync(path.join(staging,'kit-'+number+'.png'),jersey.image.toBuffer('image/png'));
  const data={id, number, width, moves, frames, geo};
  fs.writeFileSync(path.join(staging,'athlete-'+id+'.json'),JSON.stringify(data,(_,v)=>
    typeof v==='number' && !Number.isInteger(v)? +v.toFixed(7):v));
  console.log(number,geo.position.length/3,'vertices',frames.length,'poses',moves);
}
for(let i=0;i<4;i++) actor(i);
fs.writeFileSync(path.join(staging,'palette.json'),JSON.stringify(athleteSkin));
