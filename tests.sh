#!/bin/bash

# 1. Strip only: clears trailing whitespace, keeps 4/8 spaces
./tabspace test.c --strip && cat -A test.c

# 2. Auto (4 spaces -> tabs): ^I, ^I^I
./tabspace test.c && cat -A test.c

# 3. Tabs -> 2 spaces
./tabspace test.c -w 2 && cat -A test.c

# 4. 2 spaces -> 4 spaces (the case that used to mangle into ^I  )
./tabspace test.c -w 4 && cat -A test.c

# 5. Explicit -s -w 2 (4 spaces -> 2 spaces)
./tabspace test.c -s -w 2 && cat -A test.c

# 6. Explicit -s on 2-space file: idempotent (stays 2/4 spaces)
./tabspace test.c -s && cat -A test.c

# 7. Explicit re-indent (2 spaces -> 4 spaces)
./tabspace test.c -s -f 2 -w 4 && cat -A test.c

# 8. Explicit -t -f 4 (4 spaces -> tabs): ^I, ^I^I
./tabspace test.c -t -f 4 && cat -A test.c

# 9. Explicit -t on tabs: idempotent (^I, ^I^I)
./tabspace test.c -t && cat -A test.c

# 10. Auto (tabs -> 4 spaces)
./tabspace test.c && cat -A test.c

# 11. Mismatched input width (4 spaces -> tabs at --from 2): ^I^I, ^I^I^I^I
./tabspace test.c -t -f 2 && cat -A test.c

# 12. Flags before filename (2/4 tabs -> 4/8 spaces at -w 2)
./tabspace -s -w 2 test.c && cat -A test.c

# 13. Long flags (4 spaces -> 2 spaces)
./tabspace test.c --spaces --from 4 --to 2 && cat -A test.c

# 14. Inferred -t (2 spaces -> tabs): ^I, ^I^I
./tabspace test.c -t && cat -A test.c
