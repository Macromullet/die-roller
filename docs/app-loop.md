# App loop and UI

**Read alongside:** [app.js](../web/js/app.js), [index.html](../web/index.html), and [styles.css](../web/styles.css).

## Browser frames are not physics steps

`roll()` guards against starting a second throw, calls `launch(count)`, and creates the active roll state: the dice plus their elapsed quiet time. It resets the timer, shows a settling message, and requests a frame.

`frame(now)` accumulates elapsed wall-clock time in `remainder`. While there is at least one physics step's worth of time available, it subtracts `DT` and calls `advance()`. It draws at most once per browser frame. At roughly 60 frames per second, about four 1/240-second physics steps fit into each frame. A slow frame can run more steps, but the normal mode caps elapsed time at 67 ms so a pause in rendering doesn't trigger an unbounded catch-up.

**Skip animation** adds a larger time chunk per callback and skips intermediate draws. It doesn't substitute a random result or increase the solver's timestep. Once `advance()` reports settling, both modes read the same upward faces and draw the final pose.

## When the app draws

- **Idle or resized:** initial dice use display poses from `staged()`. Changing the count or resizing the scene invalidates the image and resets the sample counter. These display poses are not recorded as rolls.
- **Rolling:** the app calls `draw(dice, -1, now)` with the latest pose unless animation is skipped. The negative sample index tells the GPU renderer to use its motion settings.
- **Settled:** the app draws numbered samples up to the renderer's sample budget, then stops scheduling frames. Canvas 2D needs one sample; WebGL uses twelve to refine the still image.

The app tries WebGL 2 first. If unavailable, it requests a 2D context. If WebGL setup fails after a context has been assigned, or if the context is lost later, the app replaces the canvas before selecting Canvas 2D: the original element cannot simply switch its context type. The active dice and timing state live outside the renderer and survive the swap.

## Where UI state lives

The controls prevent overlapping throws and count changes mid-roll. The Space shortcut avoids taking over native interactive elements such as buttons and inputs. The result area is an ARIA live region and adds accessible labels to the individual pip tiles.

History keeps up to six arrays of face values in `localStorage`, so totals can be recalculated from those values. Loading checks the shape and valid face range before displaying saved rolls. If storage is unavailable, the current page can still roll and keep history in memory.

Physics reports impacts through an optional callback. After the user enables sound, the app uses Web Audio to synthesize a short hit whose tone depends on the surface and whose amplitude depends on speed. Sound is throttled so nearby contact points don't all play at once. Physics itself needs neither a browser nor an audio device.

**Try it:** open the page with DevTools, set a breakpoint on the settling branch in `frame()`, and roll with and without **Skip animation**. The intermediate frame count changes, but both paths enter the same scoring code.
