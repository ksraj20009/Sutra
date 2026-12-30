# Sutra (working name), version 3

A small compiled language with its own compiler, written in itself.
Needs only Linux on 64-bit Intel/AMD.

## Use it
    chmod +x sutra
    ./sutra < ai.sutra > ai
    chmod +x ai
    ./ai

From a phone: upload the zip in Google Colab (folder icon), then run:

    !unzip -o sutra-v3.zip && chmod +x sutra && ./sutra < ai.sutra > ai && chmod +x ai && ./ai

## Examples
`greet` asks questions. `ai` is one neuron that learns. `apps` uses other programs.
`school` uses things and files. `website` is a web server. `hello` is the basics.

## The language
    ask "Your name?" into name          ask number "Age?" into age
    ask decimal "Height?" into h        say name   (or print)

Numbers (whole and decimal):

    set x to 5            set y to 2.5
    add 1 to x            subtract 2 from x      multiply x by 3     divide x by 2
    plus, minus, times, divided by, remainder
    whole of y    round of y    root of y    decimal of x

Checks: is, is not, is less/smaller than, is more/greater/bigger than,
is at least, is at most, starts with, and, or, not.

Data:

    shared count                     shared decimal price
    shared list a size 100           shared decimals w size 100
    shared growing list s size 100   add 7 to s       clear s      size of s
    shared text page size 4000       add "hi" to page
    thing student:                   (fields below, indented)
        marks
        decimal height
        text name size 30
    shared student class size 30     name of item 0 of class

Flow:

    if ...:   otherwise if ...:   otherwise:   while ...:
    repeat 3 times:    for i from 1 to 10:    for each s in class:
    leave     stop

Actions:

    to double with n:                to decimal half with decimal x:
        give back n times 2              give back x divided by 2
    say double of 4                  do greet        (an action with no answer)

## Files, apps and web (each needs permission first)
    allow file "a.db"        save s to file "a.db"      load s from file "a.db"
    allow program "curl"     run "curl" with "-s", address into page
    allow port 8080          serve on port 8080 into request:  reply page

`status` is the last program's result (0 means it worked). `run` gives each input
straight to the program, with no shell. Permission names the program, not what it may do,
so allowing a program such as `sh` allows anything.

## Limits
Sizes are fixed. Decimals show up to 6 places. Very large decimals cannot be shown.
The web server serves this computer only, one visitor at a time.
Lists of decimals are written `decimals`. A typed answer longer than its text is cut.

## Not built yet
Inheritance, unlimited memory, more than one source file, outside code libraries,
graphics, chips, robotics, quantum, Windows, Mac, phones.

## It builds itself
    ./sutra < sutra.sutra > sutra2 && chmod +x sutra2 && cmp sutra sutra2 && echo identical

Keep a copy of a working `sutra` before changing its source.
