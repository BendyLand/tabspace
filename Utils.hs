module Utils
    ( Mode (..)
    , classifyFlag
    , detectMode
    , extractSpacesPerTab
    , splitArgs
    , extractFilename
    , inferMode
    , convertTabsToSpaces
    , convertSpacesToTabs
    , stripTrailingWhitespace
    ) where

import Data.Char (isSpace, toLower)
import Data.List (dropWhileEnd, intercalate, isInfixOf, partition)
import Data.Maybe (listToMaybe, mapMaybe)
import Text.Read (readMaybe)

data Mode
    = ToTabs
    | ToSpaces
    | StripOnly
    deriving (Eq, Show)

classifyFlag :: String -> Maybe Mode
classifyFlag raw
    | "tab"   `isInfixOf` s = Just ToTabs
    | "space" `isInfixOf` s = Just ToSpaces
    | "strip" `isInfixOf` s = Just StripOnly
    | otherwise             = Nothing
  where
    s = map toLower raw

detectMode :: [String] -> Maybe Mode
detectMode = listToMaybe . mapMaybe classifyFlag

extractSpacesPerTab :: [String] -> Int
extractSpacesPerTab flags =
    case mapMaybe parsePositive flags of
        (n : _) -> n
        []      -> 4
  where
    parsePositive f = do
        n <- readMaybe (dropWhile (== '-') f)
        if n > 0 then Just n else Nothing

isFlag :: String -> Bool
isFlag ('-' : _) = True
isFlag _         = False

splitArgs :: [String] -> ([String], [String])
splitArgs = partition isFlag

findFilename :: [String] -> Maybe FilePath
findFilename args =
    case filter ('.' `elem`) args of
        [file] -> Just file
        _      -> Nothing

extractFilename :: [String] -> Maybe FilePath
extractFilename [file] = Just file
extractFilename args   = findFilename args

splitLines :: String -> [String]
splitLines "" = [""]
splitLines s =
    let (line, rest) = break (== '\n') s
    in case rest of
        []       -> [line]
        (_ : xs) -> line : splitLines xs

joinLines :: [String] -> String
joinLines = intercalate "\n"

isBlank :: String -> Bool
isBlank = all isSpace

isSpaceOrTab :: Char -> Bool
isSpaceOrTab c = c == ' ' || c == '\t'

trimTrailing :: String -> String
trimTrailing = dropWhileEnd isSpaceOrTab

inferMode :: String -> Mode
inferMode contents
    | tabCount > spaceCount = ToSpaces
    | otherwise             = ToTabs
  where
    (tabCount, spaceCount) = foldl' countLine (0 :: Int, 0 :: Int) (splitLines contents)
    countLine acc@(tabs, spaces) line
        | isBlank line = acc
        | otherwise =
            case line of
                ('\t' : _) -> (tabs + 1, spaces)
                (' '  : _) -> (tabs, spaces + 1)
                _          -> acc

convertLine :: Mode -> Int -> String -> String
convertLine ToSpaces spacesPerTab line =
    let trimmed = trimTrailing line
        count   = length (takeWhile (== '\t') trimmed)
        prefix  = replicate (count * spacesPerTab) ' '
        rest    = dropWhile (== '\t') trimmed
    in prefix ++ rest
convertLine ToTabs spacesPerTab line =
    let trimmed = trimTrailing line
        spaces  = length (takeWhile (== ' ') trimmed)
        count   = max 1 (spaces `div` spacesPerTab)
        prefix  = replicate count '\t'
        rest    = dropWhile (== ' ') trimmed
    in prefix ++ rest
convertLine StripOnly _ line =
    trimTrailing line

convertTabsToSpaces :: String -> Int -> String
convertTabsToSpaces contents spacesPerTab =
    joinLines (map step (splitLines contents))
  where
    step line
        | isBlank line = line
        | ('\t' : _) <- line = convertLine ToSpaces spacesPerTab line
        | otherwise = line

convertSpacesToTabs :: String -> Int -> String
convertSpacesToTabs contents spacesPerTab =
    joinLines (map step (splitLines contents))
  where
    step line
        | isBlank line = line
        | (' ' : _) <- line = convertLine ToTabs spacesPerTab line
        | otherwise = line

stripTrailingWhitespace :: String -> String
stripTrailingWhitespace contents =
    joinLines (map step (splitLines contents))
  where
    step line
        | isBlank line = line
        | otherwise    = trimTrailing line
