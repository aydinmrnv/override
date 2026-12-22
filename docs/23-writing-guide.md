# Writing guide for lessons

Read this before writing or rewriting any lesson text. It exists because Aydin tried the lessons on 2026-12-22 and found that they sound unnatural and don't explain well.

**Status:** the voice is waiting for Aydin's OK on the first rewritten lesson (`s05-l01`, "Opening a website").

## What was wrong

We read eight lessons from seven units start to finish and measured all of them. The same five problems came up everywhere.

1. **Clipped sentences.** The average sentence on a teach card has 10 words, and most have the same shape. Read aloud, it sounds like a list of notes, not like a person.
2. **Facts without reasons.** Only about 1 sentence in 20 on the teach cards says why, with a word such as "because" or "so". The learner is told what happens but can't work out why, so there is nothing to understand, only something to memorize.
3. **Names before needs.** A new word is given with a short definition ("the client: the one that asks") before the learner has met the problem it solves.
4. **Slogans as explanations.** "Name to address, then request, then data." That only makes sense to someone who already knows the answer.
5. **Words the lesson never taught.** For example, an answer asked "does the name resolve?" and no card had said what "resolve" means.

## How to write

Write the way you would explain it to a friend sitting next to you.

1. **Start with a situation.** Say what someone is trying to do or what goes wrong. Then bring in the idea that helps.
2. **Always say why.** Every teach step needs the reason or the consequence. If a step only states a fact, it isn't finished.
3. **Connect the sentences.** Use "so", "because", "but", "then", and "that's why". Each step should follow from the one before it.
4. **Let sentences vary.** A sentence of 20 words is fine if it reads easily. Don't cut one thought into three pieces.
5. **Introduce a term when it's needed.** Explain the thing first and then name it: "it sends a message asking for the page. That message is called a request."
6. **Compare only when it really helps.** Use one everyday comparison that matches how the thing works, such as DNS and the contacts on a phone. Then leave it.
7. **Write whole sentences in small places too.** Notes under a diagram, replies, and wrong answer messages should also read like a person wrote them. A short label can stay a label.
8. **Use contractions** ("don't", "it's") and "you".
9. **Explain the answer.** The text after a question says why the answer is right. It doesn't repeat the answer in shorter words.
10. **Say what a wrong answer gets wrong.** Say what the chosen part really does, and why that doesn't help here.
11. **Only ask about what was taught.** If a question or an answer uses a term, a card before it has explained it.

Then read the whole lesson aloud from the first card to the last question. Rewrite every sentence that you wouldn't say to someone.

## Before and after

| Before | After |
|---|---|
| Computers find each other by number, not by name. DNS turns the name shop.com into the server's address. | First, your browser has to find the computer that runs shop.com. Computers on the internet are reached by a number, called an IP address, so the browser asks DNS for it. DNS works like the contacts on your phone: you look up a name and get the number. |
| Has a name, not an address | You typed a name, but it needs an address |
| Name to address, then request, then data. Most online shops work like this. | DNS gives the browser the address, and the database gives the server the products. Most online shops are built from these same parts. |
| The product list has to come from somewhere that keeps it. | The server still has nowhere to get the products from. |

## What stays the same in a rewrite

- The right answer, the order of a path, and the parts of a design. If a better text would need a different answer, it's a new exercise.
- The checked facts and their sources. A new fact needs a source, and it gets checked like the others.
- The limits: at most 3 sentences on a teach card body or step, and 2 in an explanation. The pipeline and `docs/12-data-models.md` have the lengths for the other fields.
- The right answer must not stand out as the longest or most careful one.
- No em dashes, no product name, no emoji.
