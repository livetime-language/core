# Memory, docs and comments
The "memory/" folder holds what agents need to know about the project (store memories only there and reference each file in this document). Memory, this document and code comments describe the code as it is now. Git history tells how it got there.
- Write only what lasts and isn't obvious from the code: what the next agent would get wrong without it. Most tasks need no new memory. A detail of one place belongs in a comment there.
- Don't write about incidents (accidents, bugs you fixed, outdated builds), dates, versions, what the code used to do or how you changed it.
- When your change makes something wrong, fix or remove it. When you edit a section, cut what is no longer relevant. Shorter is better.

# Fast, efficient, elegant code
Write fast, efficient, elegant code. Keep code short, simple and easy to reason about.
Avoid small, trivial functions. Avoid functions you only call once (unless there is a good reason).
For constant values (the name, text or color of each value of an enum or key), prefer a list or dictionary of typed objects over functions with a `switch`: the values of a key stay together, a list keeps their order in one place, and code reads fields instead of calling a function per value. One object per line, without commas:
```l
Medal
	string rank
	string name
	Color color
const Medal[] medals = [
	{rank:"gold",	name:"Gold medal",	color:#ffd700}
	{rank:"silver",	name:"Silver medal",	color:#c0c0c0}
]
… medals.find(.rank == player.rank).name
```

# Descriptive naming
Prefer long, descriptive names over short ones that don't convey fully what they do.
For function names, prefer verb phrases over nouns (e.g. "findNodeToReuse" instead of "reusableNode").
# Ask to write migration or backward compatibility
Only implement migrations or backward compatibility if the user asks you to. If a change requires it, ask the user if you should write a one-time script (e.g. to update setting files or the production database) or implement backward compatibility. Run the script yourself for this worktree's database; give the other runs to tell_user_to_run_later (after_merge for the main checkout; for production before_deploy or after_deploy, depending on whether the new version needs it before it runs, each with a dry run if it can have one), never write them in your reply.
# LiveTime Programming Language
LiveTime uses indentation with tabs to indicate a block of code. Always use tabs for indentation (never spaces).

# Build and test
Build, run and test the app with the tool build_and_test after each change, it returns any compiler errors or runtime errors. Run "livetime build" only if you need the compiled JavaScript file or don't have build_and_test.

# LiveTime bugs
If you find a bug in the LiveTime compiler, add it to this section in lib/core/general.md. Append a test that reproduces it to /Users/heiko/Projects/LiveTime3/src/compiler.livetime.test and add a task to the LiveTime3 project. The task should include removing any workaround in the codebase and the bug's entry in general.md.
- `@` in string, template and regex literals of `js` bodies is removed before a name and also before `)` (it escapes identifiers outside literals): write `"\x40scope/package"`, `/\x40(\w+)/`, `/(?:[^\/]*\x40)?/`.
- A `for x in list` declares its own index `i` before it evaluates `list`, so neither `list` nor the loop's body can use an outer `i` (a loop variable: "Cannot access 'i' before initialization"; a parameter: silently the loop's index): name the outer variable otherwise.
- A function of `struct float` or `struct int` that isn't `inline` is emitted as `float.prototype.name = …`, which throws when the bundle loads (`float` is a plain object): make it `inline` or a static function that takes the number (`Time.formatDuration`).
- A class declared `dynamic Name` (`dynamic HTMLElement`, also with a `js` name) doesn't emit its functions that aren't `inline`, only the calls of them, which throw "is not a function": make them `inline js` or static functions of another class (`html.moveNodesBehind`).
- A lambda that returns a `float` gets the overload that takes `int(T)` when there is one that takes `float(T)` too, and its result is floored: `list.withMax.order` emits `withMax(it => Math.floor(it.order))`, so 1024 and 1024.5 are equal. Use `(list.sortBy.order).last`.
- A default argument that is a member of the called object (`edit: string command, Item[] items = selectedItems`) is read from the caller's `this`: `explorer.edit command` emits `explorer.edit(command, this.selectedItems)`, also in lambdas of the same class (`this` is the lambda). Default to `null` and replace it in the body.
- `a ?? b` isn't null-coalescing: in an assignment it is "Unexpected token", as an argument of a command call (`input a ?? b, width:…`) it compiles without a problem into two arguments, `a` unresolved (`_global.a`). Write `a != null ? a : b`.
- An `inline` function that passes its `string` parameter on to a `Reference<string>` parameter (`editableText model`) emits an empty argument (`html.editableText(, …)`), a syntax error only `node --check` of the bundle shows: call the function that takes the `Reference` directly.
- An `inline` function that passes its `void()` parameter on to a function that isn't inline (`editableText …, onClick`) emits the lambda's body as a bare block, not a lambda: call that function directly.
- A local variable or an expression passed to a `Reference` parameter (`editableText model:name` with a local `name`, `commandPalette.set id, isChecked:x != null`) emits an empty argument (`html.editableText(, …)`) without a compiler error: pass a member variable.
- An argument substituted into an `inline js` body is captured by the body's own lambda parameter of the same name: `list.filter(other.includes(.))` emits `other.some(a => a._equal(a))` (`.` is `a`), true for any struct when `other` isn't empty. Name the item in a loop instead of `.`.
- A `for x in list` whose item has a name the JavaScript emitter reserves (`bar`, `foo`, `self`, `window`, `Image`, …: its `reservedNames`) declares it unescaped but uses it as `$bar`: "$bar is not defined". Name the item otherwise.
- A string of a `js` body with `{ \"` inside the brackets of a call, on a line outside any `{ }` block of the body (`await run("powershell", ["-Command", "… | ForEach-Object { \"$($_.ProcessId)\" }"])`), makes the compiler read the members after the function as its body: "Unexpected token" in a later member. Inside an `if(…) { }` block it compiles; otherwise avoid braces in the string (`ConvertTo-Json`).
- A declaration whose value is a `dynamic` expression clamped with `atLeast` or `atMost` (`float left = box.left atLeast 0`, also `(x - box.left)/box.width atLeast 0 atMost 1`) emits the `let` inside the clamp (`(let left = box.left < 0 ? 0 : let left = box.left)`), a syntax error only `node --check` of the bundle shows: declare the variable, then clamp it in an assignment.
- A variable named `arguments` is emitted unescaped (`let arguments = …`), which strict mode forbids, a syntax error only `node --check` of the bundle shows: name it otherwise.
- The word `await` in a nested function of a `js` body (`js string scriptOf` with `socket.onmessage = async ({data}) => { await … }`) makes the function itself async: its callers get a Promise instead of the string, without an error. Write the nested function with `then`.
- The shorthand `{from}` in a dictionary (`string[string] values = {from, to:"b"}`) emits an empty key (`[["", from], ["to", "b"]]`) without an error: write `{from:from, to:"b"}`.
- `\u{1f3fb}` (hexadecimal digits that look like a number with a suffix) in a regex literal of a `js` body is emitted as `\u{1.03.0b}`, a syntax error only `node --check` of the bundle shows: write a property (`\p{Emoji_Modifier}`) or the surrogates (`\ud83c\udffb`).

# LiveTime pitfalls
- Only files directly in `src/` are compiled, not files in subfolders.
- In `.livetime/targets.lc`, values of `Common` override those of a target.
- Library files are merged alphabetically: a file that adds to a unit (`unit html`) and sorts before the unit's own file breaks it. Start it with `global static class html`.
- Static classes are initialized before the other classes: a field of a static class whose value reads a `const` list or object of another class (directly or in an object literal) gets `undefined`. Declare the `const` in the static class, above the field.
- Bundles are strict mode: assigning to an undeclared variable throws (use `window.x` in `js` bodies).
- If the console shows a SyntaxError or the app stays empty, the compiler emitted invalid JavaScript without an error: run `livetime build`, then `node --check dist/pb_public/main-v<N>.js` shows the line.
- Arguments continued on the next line need a trailing comma.
- Continued parameters must align under the first parameter, otherwise they become the body.
- A comment on an indented line below a member variable becomes its body (the variable turns into a function): put comments above it.
- `switch` cases can't list several values.
- `switch` on `dynamic` needs a cast: `switch (string)message.type`.
- A function without parentheses on a `dynamic` value is passed, not called: `statistics.branch.toLowerCase` is the function itself. Assign to a `string` variable first.
- `(dynamic[])(expr).field` casts `(expr)`: assign to a `dynamic` variable first. An argument `(a or b).member` fails the same way.
- An object literal can't continue on the next line: set the other fields afterwards.
- `a or b` of numbers is a `bool` (`(counts[key] or 0) != n` doesn't compile): write `a ? a : b`. Strings and `dynamic` values keep JavaScript's `||`.
- Functions that call themselves need a return type.
- A `catch` whose body is only a comment doesn't compile (the error lists the overloads of `try`): give it a statement.
- A parameter named like a CSS property (`icon`) is passed as that style in shorthand (`div icon`): use another name.
- An argument whose last name equals a parameter's name is passed as that parameter (`textIn(selection.to, p)` passes `to`): use labels.
- `row`, `column`, `field`, `span`, `call`, `base` and static class names (`file`, `data`, `storage`, `html`, `system`, `app`) can't be variable names.
- In a subclass of a class of the app (`Base Sub`), `type` is a member: name variables otherwise.
- Lambdas have implicit parameters (`it`) that hide outer variables: don't name locals `it`.
- A function `valueOf` of a static class isn't called: its calls get JavaScript's `Object.prototype.valueOf` (the class itself). Name it otherwise.
- An `onClick:` on a line of its own below the children of an element belongs to the last child, not to the element: write it on the element's line.
- Inside `onClick:`, `.` is the event: name the loop variables a handler needs.
- In a one-line lambda, `if c then a; b` puts `b` into the `if`.
- A lambda argument that starts with the name of a function variable (`onClick:close; save`) passes that variable: call it with `close()`.
- Stored lambdas are objects: `js` bodies call them with `.invoke(...)`.
- A dictionary (`Task[string]`) is a JavaScript `Map`: `js` bodies use `get`, `set` and `has` (`dict[key]` reads and writes a property beside its entries).
- A stored lambda copies the locals it uses: assigning one inside it (`run(() => state = compute())`) changes only its copy, without an error. Assign a member variable.
- A local variable of a function type (`void(string text) replace = …`) doesn't compile: call the stored field or parameter directly (`spellCheck.replaceContextMenuProblem(replacement)`).
- Members without parameters that compute their value (`Run run => …`, `int count` with a body) are functions in `js` bodies: call them (`browser.run()`), a field is read as it is.
- Function types have no async variant: to await a lambda, take a `stored void()` parameter and `await (dynamic)run()`.
- A `void()` assigned to a field drops the Promise of an async lambda.
- `new SomeClass()` in `js` bodies gets no field defaults (LiveTime passes them at its call sites): create LiveTime objects in LiveTime code.
- `inline js` functions are inlined, not emitted: JavaScript can't call them.
- Functions called from `js` bodies get no default arguments (LiveTime fills them in at its call sites), they are `undefined` there: pass all of them or set them in the body.
- A function that only `js` bodies call is not emitted: call it from LiveTime code too, or write its logic in the `js` body.
- Inline members of event types must be `inline js` with `this.`.
- An `interface` of a browser type (`DragEvent`) gets its methods on the browser's prototype, replacing them: declare them `inline js`. A class of that name hides the browser's.
- An `inline` function that returns a comparison needs parentheses around it: `inline js bool isLeft() this.button == 0` makes `not ev.isLeft` `!ev.button == 0`.
- `inline` functions substitute their argument expressions: assigning to a field of a parameter changes nothing, and a parameter used more than once evaluates its argument each time unless it is declared `ensureSingleExecution` (`atLeast`, `mod`).
- `list.includes(x)` on objects throws if `x` is null.
- A struct read from a list is a copy: change items in `for s in list` or assign the copy back.
- `{0 -2 6 -2}` without commas subtracts (`{0-2, 6-2}`): write `margin:{top:0 right:-2 bottom:6 left:-2}`.
- A method redeclared in a subclass extends the base method (the base runs first); with `override` it replaces it.
- `object.fromYaml` uses YAML 1.2 (`yes` is a string) and returns plain objects unless a mapping is tagged with a class name.
- An unlabeled argument goes to the first free parameter of its type, not the next one: `drawImage image, pos, layer:l, a` passes `a` as `scale`, not `alpha`. Label it.
- `input.justJoinedPlayers` returns ids: add `input.players.find(.id == playerId)` to the app's player list, not a new `Player` (`touch.by` never equals a copy).
- A `Color` in a string is `#rrggbbaa` (`"{#004979}"` is `"#004979ff"`): a CSS selector for an attribute value (`[stroke='#004979']`) needs the literal.
- `for i = a to b step -1` counts down over the range `a` to `b` (`b - 1` first, `b` excluded): `for i = n to 0 step -1` is empty, write `for i = 0 to n + 1 step -1`.
- A `{` in a string literal starts interpolation, also in the pattern of a `Regex` (`[0-9a-f]{7}` becomes `[0-9a-f]7` without an error): write `\{`.

- In Electron's renderer the global `WebView` is Electron's class of the webview element, which hides the library's `WebView`: its static functions must be `inline js`.
Add new pitfalls to this list in lib/core/general.md.