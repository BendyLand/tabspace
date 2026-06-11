open System
open Utils

let handleConversion (file: string) (mode: Mode) (spacesPerTab: int): string =
    match mode with
    | ToTabs -> convertSpacesToTabs file spacesPerTab
    | ToSpaces -> convertTabsToSpaces file spacesPerTab
    | StripOnly -> stripTrailingWhitespace file
    | _ ->
        printfn "You shouldn't be here"
        exit 2

let runProgram (args: string[]): int =
    let flags, nonFlags = splitArgs args
    let filename = extractFilename nonFlags
    let spacesPerTab = extractSpacesPerTab flags
    try
        let text = readFile filename
        let mode = detectMode flags
        match mode with
        | NeedsInferring ->
            let mode = inferMode text
            let result = handleConversion text mode spacesPerTab
            writeFile filename result
        | _ ->
            let result = handleConversion text mode spacesPerTab
            writeFile filename result
        printfn "File written!"
        0
    with
        | _ ->
            printfn "File not found"
            1

let printHelp () =
    printfn """
    Usage: tabspace <file> [flags]
    Flags:
        -tabs   : Convert to tabs.
        -spaces : Convert to spaces.
        -strip  : Strip trailing whitespace only.
        -N      : Spaces per tab (e.g., -2, -4; Default: 4).

    Examples:
        # Auto-detect and convert
        tabspace main.c

        # Convert tabs to 2-space indentation
        tabspace main.c -space -2

        # Convert spaces to tabs (4 spaces = 1 tab)
        tabspace main.c -tab -4

        # Strip trailing whitespace only
        tabspace main.c -strip
    """
        
[<EntryPoint>]
let main args =
    match Array.length args with
    | 0 ->
        printHelp ()
        1
    | _ ->
        runProgram args

