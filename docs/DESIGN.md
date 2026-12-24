# Design and wording

Platewise follows the look of SmartGym, a well-known iPhone and Watch workout app. We borrow layout ideas and tone. We do not use its name, icon, exercise artwork, screenshots or sentences.

## What we borrow, and why it works

| Pattern | Why it works | Where it is |
| --- | --- | --- |
| Charcoal screens with raised cards | Dark reads well mid-set; a card groups what belongs together without borders | `Theme.background`, `Theme.card`, `appScreen()`, `card()` |
| Lime means "chosen" or "done" | One color with one meaning is learned in seconds | chosen options, finished set circles, trained days, tab bar |
| Blue capsule means "do this" | Actions never look like selections | `PrimaryButtonStyle` |
| A figure beside each exercise | People find a movement by its shape faster than by its name | `MovementThumbnail` in lists, `MovementView` in a workout |
| Numbered set circles | Progress through an exercise is visible at a glance | `WorkoutSetRow` |
| A ring for rest | A shrinking shape can be read from the floor, digits often cannot | `WorkoutRestRow` |
| Big numbers with a sentence | The number is for a glance, the sentence says what it means | History month, Today's week |
| An Explore tab of colored cards | Gives browsing its own place, apart from your routines | `ExploreView` |

What is ours: the loaded barbell drawing, the drawn moving figures and muscle maps, the Today tab and the rule-based weight suggestions.

## Color

- Highlight: lime `#A4F20A`, deepened to `#3F6E00` for text and thin lines in light mode, where bright lime disappears on white. Always use `Theme.mark(accent)` for marks and `Theme.plate(accent)` for fills with `Theme.onAccent(accent)` text.
- Actions: blue, with white text.
- Background `#16171E`, card `#23242E`, field `#31323F`. Light values are in the asset catalog.
- Dark is the default. Settings has Light and Match iPhone.
- State is never shown by color alone: a filled shape, a mark or words come with it.

## Wording

| Kind | Rule | Example |
| --- | --- | --- |
| Screen titles, section titles, buttons | Title Case, verb first on buttons | Add Exercises, This Week, Start Workout |
| Explanations | Sentence case, one or two short sentences | A routine is a workout you save and repeat. |
| Exercise targets | Commas, biggest first | 4 sets, 8 reps, 135 lb |
| Summaries | A full sentence about you | You worked out 8 times in December. |
| Choices with no wrong answer | Say so | Not sure? Start anywhere. You can use all three later. |
| Errors | What happened, then what to do | The workout did not start. Try again. |
| Empty screens | What will be here, then one button | After your first workout... Go to Today |

Words stay the same everywhere: routine, workout, exercise, set.

## Accessibility

Dynamic Type up to accessibility sizes (drop the figure, stack side-by-side items), VoiceOver labels that read as sentences, 44 pt targets, Reduce Motion respected.
