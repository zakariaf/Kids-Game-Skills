# Motion review checklist

Built from what the motion judge actually found in the worked example (Scribble Friends), each item green in unit tests at the time. Use it when reviewing any moment from strips or films. The judge rubric, verdict format and severities are owned by `render-judge-fix-loop`; this is the motion-specific list.

## How to look

1. Render the moment as a film at 30 fps or more, with drawn fingers and an event log of cues with times (`render-judge-fix-loop`). Make denser films (60 fps, or a strip every frame) for anything under half a second.
2. Extract consecutive frames and view them as a contact sheet with small steps.
3. Measure, do not guess: per-frame position and scale of the moving parts, from the pose in a simulated-time test or from the pictures. Report numbers in points per frame and in milliseconds.
4. Review each moment in normal and calm form, at the smallest and largest device sizes, in both orientations if the game rotates.
5. Read the event log beside the frames: every sound should have a motion that makes it, and every landing a sound.
6. Suggest exact numbers in each finding (a new spring pair, a new duration, a new limit).

## The checklist

| Look for | Real finding (worked example) | Usual fix |
|---|---|---|
| **Single-frame snaps** | Friends jumped sideways in one frame mid-journey when legs changed to fins: 15.8 pt on iPad, 9.4 pt on phone. A landing added in a repair made every friend jump up in one frame, 4 % of the short side (about 33 pt on iPad). | Never swap a rig, a shape or a parent in one frame: fold the old to zero, swap at zero, grow the new (the worked example folds limbs over 150 ms and opens them over the next 150 ms). Add the track to the lint table. |
| **Linear robotic moves** | The walk to the bedtime huddle went from standing to 65 pt/s in one frame and stopped dead on the seat. A flight out of the book moved about 8.5 pt per frame in nearly a straight line for 50 frames, "a slide through the air more than a jump". | Ease velocity in (`velocity += (wish - velocity) * min(1, dt * 3.5)`) and let the wish fall off near the goal; give flights an arc and eased speed. |
| **Dead starts** | A page turn did nothing for 100 ms after the tap. A dance's first big move came 0.65 s after the tap. The chooser wall and book cover used cubic in-out, "so they answer late and then snap". | First visible change on the first frame or two: `outQuad`, `outCubic` or a spring from 0, not a slow-start ease. Put a hop on beat 1 of a dance. |
| **Too fast for a small child** | After its dead start, the page crossed in about 230 ms and the friends on it folded flat in 2-4 frames. Cloud banks crossed the screen in about 0.12 s at the camera's peak speed. | Lengthen; replace cubic in-out with `smooth` or a spring on whole-screen moves; keep big moves at a pace a child can follow (guidance: several hundred ms for anything the child should watch, tuned from strips). |
| **Uneven hardness** | On a page turn the friends snapped upright in about 65 ms, while on opening the book the same stands took a spring of about 190 ms, so the turn felt harder than the opening. | One spring pair per kind of move, used everywhere that move happens. |
| **Sliding feet** | Feet slid 14-16 pt per touchdown because the gait ran on a fixed 1.7 Hz clock while the body moved at constant speed. A friend landed before reaching its seat, then slid on standing legs the rest of the way. | Shared pace (`character-life.md`); land where the body comes to rest; speed scaled with body size. |
| **Ghost frames** | As a picked arch flew at the camera and faded, a giant ghost of its friend lay over the real friend for about five frames. A friend jumping out of the book vanished for one frame and reappeared smaller with a one-frame dark shadow. A double moon showed for about 6 frames in a cross-fade. | Hand over between two representations of one thing (a snapshot and the live body, an old and a new stage) while one of them is invisible; never cross-fade two copies at different sizes or places. Check the first and last frame of every hand-over. |
| **Dead stops** | A journey leap ended at about 8 pt per frame straight to 0, then the friends hung still for about 0.6 s while the camera raced past. | Carry arrival speed into a squash and settle spring; keep a small idle drift alive during any wait. |
| **Sound without motion (or the reverse)** | A `land` sound and thud played on a journey where nobody landed; a water splash played arriving on dry ground. | Cues follow what is shown; context-dependent cue lists with a test. |
| **Missing anticipation or follow-through** | (rubric item) | Add a counter-move or gather before; let loose parts lag on their own springs after. |
| **Two things fighting for attention** | (rubric item) Two lessons from one scribble overlapped each other. | Serialise; stagger; dim the world under the main event. |
| **One-frame swaps of form** | The wet scribble's holes closed and its outline fattened in a single frame at the start of the hush. A large scribble lost more than half its size in the 100 ms of the pop. | Spread the change across the anticipation beat on a smooth ease, finishing by the big move. |

## What each finding becomes

- A numbered acceptance check in the design doc (a number, a test, or a named shot with what must be visible), so it cannot come back unseen.
- Where the finding is about continuity, a row in the lint table.
- Where the fix retunes a number, a pinned test.

Expect each repair to cause a new regression somewhere else (in the worked example, the landing added in one repair caused the single-frame jump found in the next round). Re-render every moment that shares an owner, director or spring with the fix, not only the one that was fixed.
