'use strict';

(() => {
  const {X,Z,RIM,WALL,WALL_BOTTOM,AXES,CORNERS,unit,sub,dot,cross,bodyExtent} = RollRoom.geometry;

  const EYE = [2.35,8.05,9.30];
  const FORWARD = unit(sub([0,-.02,0],EYE));
  const RIGHT = unit(cross(FORWARD,AXES[1]));
  const UP = cross(RIGHT,FORWARD);
  function cameraSlope(p) {
    const q = sub(p,EYE), depth = dot(q,FORWARD);
    return [dot(q,RIGHT)/depth,dot(q,UP)/depth];
  }
  const trayView = CORNERS.map(([x,y,z]) => cameraSlope([
    x*(X+RIM), y<0 ? WALL_BOTTOM : WALL, z*(Z+RIM)
  ]));
  const cameraAim = [0,1].map(i => {
    const values = trayView.map(p=>p[i]);
    return (Math.min(...values)+Math.max(...values))*.5;
  });
  function cameraFrame(width,height,dice) {
    let across = 0, up = 0;
    const include = ([x,y]) => {
      across = Math.max(across,Math.abs(x-cameraAim[0]));
      up = Math.max(up,Math.abs(y-cameraAim[1]));
    };
    trayView.forEach(include);
    // Keep the framing centered on the tray; zoom out only when a die needs more room.
    for (const d of dice) {
      const extent = AXES.map((_,i) => bodyExtent(d,i));
      for (const corner of CORNERS) include(cameraSlope(d.p.map((p,i) => p+corner[i]*extent[i])));
    }
    const top = 32, bottom = 10, sides = 10;
    const focal = Math.min(2.89,(width-2*sides)/(height*across),(height-top-bottom)/(height*up));
    return {focal, aim:[cameraAim[0],cameraAim[1]+(top-bottom)/(height*focal)]};
  }

  RollRoom.camera = {EYE,FORWARD,RIGHT,UP,cameraSlope,cameraFrame};
})();
