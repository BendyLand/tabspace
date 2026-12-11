module Main (main) where

import Control.Exception (IOException, try)
import Data.Maybe (fromMaybe)
import System.Environment (getArgs)
import System.Exit (ExitCode (..), exitWith)
import System.IO (readFile')

import Utils

handleConversion :: String -> Mode -> Int -> String
handleConversion contents mode spacesPerTab =
    case mode of
        ToTabs    -> convertSpacesToTabs contents spacesPerTab
        ToSpaces  -> convertTabsToSpaces contents spacesPerTab
        StripOnly -> stripTrailingWhitespace contents

runProgram :: [String] -> IO ExitCode
runProgram args = do
    let (flags, nonFlags) = splitArgs args
        spacesPerTab      = extractSpacesPerTab flags
    case extractFilename nonFlags of
        Nothing -> do
            putStrLn "File not found"
            pure (ExitFailure 1)
        Just filename -> do
            readResult <- try (readFile' filename) :: IO (Either IOException String)
            case readResult of
                Left _ -> do
                    putStrLn "File not found"
                    pure (ExitFailure 1)
                Right text -> do
                    let mode   = fromMaybe (inferMode text) (detectMode flags)
                        result = handleConversion text mode spacesPerTab
                    writeResult <- try (writeFile filename result) :: IO (Either IOException ())
                    case writeResult of
                        Left _ -> do
                            putStrLn "File not found"
                            pure (ExitFailure 1)
                        Right () -> do
                            putStrLn "File written!"
                            pure ExitSuccess

printHelp :: IO ()
printHelp = putStr $ unlines
    [ ""
    , "    Usage: tabspace <file> [flags]"
    , "    Flags:"
    , "        -tabs   : Convert to tabs."
    , "        -spaces : Convert to spaces."
    , "        -strip  : Strip trailing whitespace only."
    , "        -N      : Spaces per tab (e.g., -2, -4; Default: 4)."
    , ""
    , "    Examples:"
    , "        # Auto-detect and convert"
    , "        tabspace main.c"
    , ""
    , "        # Convert tabs to 2-space indentation"
    , "        tabspace main.c -space -2"
    , ""
    , "        # Convert spaces to tabs (4 spaces = 1 tab)"
    , "        tabspace main.c -tab -4"
    , ""
    , "        # Strip trailing whitespace only"
    , "        tabspace main.c -strip"
    , "    "
    ]

main :: IO ()
main = do
    args <- getArgs
    code <- case args of
        [] -> do
            printHelp
            pure (ExitFailure 1)
        _ -> runProgram args
    exitWith code
