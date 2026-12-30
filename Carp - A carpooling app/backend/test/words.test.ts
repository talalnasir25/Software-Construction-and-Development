// What single messages mean, in English and Roman Urdu. No AI and no database needed for these tests.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { asksForSame, asksNeedlessly, asksToCancel, asksToChange, asksToSwap, asksWhichRide, isThanks, isYes, saysAll, saysSameTime } from '../src/ai/words.ts';

function checkAll(check: (text: string) => boolean, yes: string[], no: string[]) {
  for (const text of yes) assert.equal(check(text), true, text);
  for (const text of no) assert.equal(check(text), false, text);
}

test('"cancel it"', () => {
  checkAll(
    asksToCancel,
    ['cancel it', 'cancel my ride please', 'can you cancel it?', 'cancle krdo', 'nahi rehne do, cancel', 'Cancel G-11 Markaz to NUST, tomorrow (Fri 1 Jan) at 8:00 AM'],
    ["don't cancel it", 'cancel mat karna', 'can i cancel later?', 'what is the cancellation fee', 'cancel karne ke kitne paise lagte hain', 'thanks'],
  );
});

test('"change it"', () => {
  checkAll(
    asksToChange,
    ['change my ride to 9 am', 'move it to 9', 'ride ka time badal do', 'G-11 to COMSATS at 9 instead', 'please reschedule'],
    ['G-11 to COMSATS tomorrow 8 am', 'my shift starts at 9', 'we are moving house', 'ok thanks'],
  );
});

test('"swap pickup and drop-off"', () => {
  checkAll(
    asksToSwap,
    ['swap pickup and drop-off', 'switch the pickup and drop-off please', 'the other way round', 'ulta kar do', 'in the opposite direction'],
    ['I am opposite the main gate', 'switch to a bike', 'exchange road', 'make it 9 am'],
  );
});

test('"the same again"', () => {
  checkAll(asksForSame, ['the same on friday', 'book it again', 'wohi ride kal bhi', 'dobara book kar do', 'back at the same time'], ['back on the same day at 5 pm', 'usi din wapsi', 'one more ride']);
  checkAll(saysSameTime, ['and back at the same time', 'usi waqt wapsi bhi'], ['the same on friday', 'the same ride']);
  checkAll(saysAll, ['cancel both', 'cancel all my rides', 'dono cancel kar do', 'sari rides cancel karo'], ['cancel my ride', 'cancel the small one']);
});

test('"yes" and "thanks", and nothing else', () => {
  checkAll(isYes, ['yes', 'ok please', 'haan kar do', 'ji bilkul'], ['yes but at 9', 'no', 'thanks']);
  checkAll(
    isThanks,
    ['thanks', 'ok thanks', 'Thank you so much!', 'great', 'perfect, thanks a lot', 'shukriya bhai', 'theek hai shukriya', "that's great"],
    ['ok', 'yes', 'thanks, make it 9 am', 'great, see you at 8 am', 'no thanks, cancel it', 'thanks but no', 'nice car please', ''],
  );
});

test('the AI asks something that the rider has already said, or that nobody needs', () => {
  checkAll(
    asksNeedlessly,
    [
      'Shall I book it?',
      'Do you want a car or a bike?',
      'What vehicle do you want?',
      'Do you want to go from F-8 to Lahore?',
      'Kya main booking kar doon?',
      'Kya aap F-8 se Lahore jana chahte hain? Agar haan, toh main booking kar dunga.',
    ],
    [
      'Where do you want to go?',
      'What time should I book it for?',
      'Kahan se jana chahte hain?',
      "I don't know Lahore. Do you want to go to another place?",
      'I can only help with rides. Do you need one?',
      'The driver has a car.',
    ],
  );
});

test('the AI asks which ride', () => {
  checkAll(
    asksWhichRide,
    ['Which ride do you want to change?', 'Which one?', 'Which of your two rides should I cancel?', 'Kaun si ride cancel karni hai?', 'Konsi wali?', 'Kis ride ko?'],
    ['What time should I book the ride for?', 'Which place do you mean?', 'Which day do you need the ride?', 'Your ride is on Friday.'],
  );
});
