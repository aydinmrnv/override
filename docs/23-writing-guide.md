# Writing guide for lessons

Read this before writing or rewriting any lesson. Aydin tried the lessons on 2026-12-22 and said the wording sounds weird and unnatural, doesn't explain well, and is the biggest problem in the app. This guide is the method for fixing that in every unit.

**Status:** Aydin called the sample lesson `s05-l01` a huge improvement (2026-12-22) and wants to play unit s05 before the other units are rewritten.

## What was wrong

We read eight lessons from seven units start to finish and measured all of them.

1. **The text reads like notes.** The average sentence on a teach step has 10 words, and most have the same shape.
2. **It states facts and skips the reasons.** Only about 1 sentence in 20 on the teach steps has a word like "because" or "so".
3. **Terms come before the learner needs them,** with a definition like "the client: the one that asks".
4. **Explanations are slogans.** "Name to address, then request, then data" only makes sense if you already know the answer.
5. **Nothing is at stake.** A server is down somewhere, and it belongs to nobody. Each exercise starts over with a new example.
6. **Exercises give away the answer.** One asked where to look, and the box for the answer said "record deleted at noon".

## What we learned from other apps

| Source | What we take from it |
|---|---|
| [Boot.dev](https://www.boot.dev/lessons/74509006-6f5a-4582-bd5d-a7cc49ec3c67) | It explains an IP address with a street address before it uses the term. The tasks are small and real: something is broken in your code, fix it. |
| [Brilliant](https://brilliant.org/resources/choosing-brilliant/how-brilliant-teaches-math/) | It often asks before it explains, so the explanation has a purpose. It starts with the simplest useful case, takes one idea at a time, and reacts to a wrong answer while the learner still remembers why they chose it. |
| [Codecademy](https://www.codecademy.com/article/http-requests) | It keeps one example through the whole text and speaks to "you". Its sentences get long and full of side remarks, which we avoid. |
| [Duolingo](https://blog.duolingo.com/explain-my-answer-now-free) | It explains an answer with the rule and the reason: what the word means, and that's why it takes this form. Lessons go from easy to harder. |
| [freeCodeCamp](https://github.com/freeCodeCamp/freeCodeCamp/tree/main/curriculum/challenges/english) | Mostly what to avoid: a lecture that lists ten terms before anything happens, and "Refer back to the notes" as the reply to a wrong answer. |
| [Oppia](https://oppia-lesson-creator-documentation.readthedocs.io/en/latest/creators/lesson-design-tools.html) | Every wrong answer gets its own reply that says why it's wrong. The reply is never a question. |
| [Humanizer](https://github.com/blader/humanizer) (writing skill, MIT) | Its list of habits that make text sound like an AI wrote it. The ones that matter for us are below. |

We could read real lesson text from freeCodeCamp and Codecademy, and detailed summaries of Boot.dev lessons. Brilliant and Duolingo only publish how they teach, and Mimo's lessons can't be read without the app. Never copy text or examples from any of them.

## The method

### 1. Plan the lesson before writing a sentence

Answer these four questions in one line each:

- **What can the learner do afterwards?** One thing, such as "find out which part of a broken site to check".
- **Who has a problem, and why does it matter?** Put the learner in the situation: your shop, your app, your customer. The problem comes first, and the idea is what solves it.
- **What would a beginner guess wrong?** These guesses become the wrong answers.
- **How does it end?** The problem from the first card gets solved, and then a new case checks that the learner can do it again.

One situation carries the whole lesson. Each exercise is the next thing that happens in it. Checkpoints reuse exercises, so each one must also make sense on its own.

The first sentence of every lesson says what the situation is: "Imagine you have an online shop that sells mugs." Don't mention it in passing, and don't count on an earlier lesson for it. Exercises say "your online shop" and "products". They never need a detail that only the card mentioned. (Aydin, 2026-12-23: the mugs came out of nowhere)

### 2. Write the teach card

- The card's body sets up the problem in 2 or 3 sentences.
- Each step answers the question that the step before it leaves open: the browser has a name but needs a number, so it has to look it up.
- Every step says why something happens or what follows from it.
- Explain a thing first, then name it: "it sends a message and asks for the page. That message is called a request."
- Don't give people names unless the lesson can't work without them, and never on arrows or inside boxes. "A customer" or "customer 214" is enough. (Aydin, 2026-12-22)
- Leave out text the learner doesn't need: a remark, a repeated fact, a second example, a clarification nobody asked for. Take each sentence away and see if anything gets harder to understand. If not, it goes. The reason why something happens stays. Two sentences are enough for most steps, and one for most explanations. (Aydin, 2026-12-22)
- One everyday comparison at most, and only if it matches how the thing works.
- Use 3 or 4 steps. If you need more, add a second card later in the lesson.

#### Real code

A lesson can show real code next to the idea it belongs to, for reading and never for typing. Don't overdo it, or it gets annoying. (Aydin, 2026-12-29)

- Use code only when seeing it makes the idea clearer, such as the line that sends an API key. Most lessons need none.
- At most two pages of a lesson show code, and one exercise. Keep it as short as it can be, 7 lines at most, with the line that matters marked.
- The text says in plain words what the marked line does. Nobody has to know the language.
- Never ask about spelling, brackets, or quotes.
- Lessons whose subject is code itself, such as reading a change or finding out why code is slow, may show more.

### 3. Write the titles

A title says what the lesson or the card explains, in words that make sense to someone who hasn't read it yet. The learner sees the lesson title in the list on Learn and small at the top of every teach page. The story belongs in the pages: "What happens when you open a website", not "Your shop won't open". If a term is new, the title says what it's good for: "How a CDN makes a site faster". (Aydin, 2026-12-22)

Every page of a teach card also has its own title, which sums up the text right below it: the card's `title` for the first page, and a `title` on each step. (Aydin, 2026-12-29: only the small text changed from page to page)

- Say what the page tells you: "A CDN keeps copies nearby", not "Copies" or "Step 2".
- At most 40 characters, better under 30. Never the lesson's title again.
- Reading only the page titles in order should give the short version of the lesson.

### 4. Write the exercises

- When the learner follows a request, keep it to 5 stops or fewer. Each note leads to the next stop. (Aydin, 2026-12-23: the order step with 7 stops felt broken)
- They get harder: first follow it, then build it, then use clues to work out what's wrong.
- The learner has to think. The clue is in the situation, such as an error message, and never in the label of the right box.
- Use pairs that look alike but have different answers. Two broken shops with two different causes teach more than one.
- In Drive the Agent, the wrong choices are things a sensible person would say. The reply shows what happens next because of that choice.
- The right choice isn't the longest, the most polite, or always in the same place.

### 5. Write the feedback

- After a question, say why the answer is right, using the clue. Don't repeat the answer.
- For a wrong part, say what it really does and why that doesn't help here.
- No blame, no "Refer back to the card", no "Great job!".
- A little humor is welcome in what happens next, never in an explanation.

### 6. Edit it

Read it aloud from start to finish. Rewrite every sentence you wouldn't say to a friend. Then look for these habits and remove them:

- three or more short sentences in a row with the same shape
- "It's not X. It's Y." when nobody said X
- a short, clever last sentence that only repeats the point
- lists of three where two would do
- announcements such as "Here is what happens" or "Let's dive in"
- notes with missing words, such as "Has a name, not an address"
- a colon that does the work of "is" or "because"
- "it", "this", or "that" when it could mean two things

## Pictures

A picture stays, or gets drawn, only if all of this is true:

1. It shows something the sentence can't: where things are, what they hold, what changes, how far, or how long.
2. It has the form of the real thing: a map for distance, a line of jobs for a queue, a branch line for a branch.
3. It has real content inside: the address, the row, the cookie, the message.
4. One picture runs through the lesson and changes with each step.
5. One color marks what moves or matters now, and nothing else.
6. Every fact in it is true on its own, also without the text.

If a rewrite drops a step, its picture goes too. Don't write text to fit a picture.

## Judge a finished lesson

Someone who didn't write the lesson reads it as a learner and gives each line 0, 1, or 2 points. A lesson is ready with at least 18 of 20 and no 0.

| Question | 2 points means |
|---|---|
| Do the titles make sense? | You know what you'll learn from the list on Learn, and each page's title sums up its text |
| Does it sound like a person talking? | No sentence sounds odd when read aloud |
| Is there a reason to care? | The first card has a problem that the learner wants to solve |
| Is every sentence needed? | Nothing can be taken away without making it harder to understand |
| Does it say why? | Every step has a reason or a consequence |
| Is every term explained before it's used? | Including the terms in answers, notes, and replies |
| Do the exercises make you think? | No right answer can be picked from its label, length, or place |
| Does each exercise add something? | No two of them test the same thing in the same way |
| Is the feedback useful? | Every explanation gives the reason, and every wrong choice gets its own reply |
| Can the learner do something new? | The last exercise is a new case, and the card taught enough to solve it |

Facts, answers, and sources are checked separately, and they must always be right.

## Before and after

| Before | After |
|---|---|
| Your browser is the client: the one that asks. Another computer, the server, answers. Here is what happens when you type shop.com. | You sell mugs online at shop.com. This morning a customer writes that your site won't open. To find out why, let's follow what happens after someone types your address. |
| Computers find each other by number, not by name. DNS turns the name shop.com into the server's address. | Computers on the internet are reached by a number, called an IP address. So the browser first has to look up the number for shop.com, and the service it asks is called DNS. |
| Visitors see "server not found". The server and database are running fine. Tap the first place to look. (The DNS box says "record deleted at noon".) | A customer sees "shop.com's server IP address could not be found." Tap the part where things went wrong. |
| Name to address, then request, then data. | Without DNS nobody can find the shop, and without a database the shop has nothing to show. |

## Limits and rules

- A rewrite keeps the checked facts and their sources. A new fact needs a source and a check. If an exercise changes so much that its answer changes, give it a new id.
- At most 3 sentences in a teach card's body or step, and 2 in an explanation. `docs/12-data-models.md` and the pipeline have the other lengths.
- No em dashes, no emoji, and never the product name.
