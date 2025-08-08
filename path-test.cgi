#!/bin/bash

# PATH Environment Test CGI Script
echo "Content-Type: text/plain"
echo ""
echo "PATH Environment Test"
echo "===================="
echo "PATH: $PATH"
echo ""
echo "Available executables:"
echo "- which: $(which which 2>/dev/null || echo 'not found')"
echo "- perl6: $(which perl6 2>/dev/null || echo 'not found')"  
echo "- raku: $(which raku 2>/dev/null || echo 'not found')"
echo "- bash: $(which bash 2>/dev/null || echo 'not found')"
echo "- curl: $(which curl 2>/dev/null || echo 'not found')"
echo ""
echo "Home bin directory contents:"
if [ -d "$HOME/bin" ]; then
    ls -la "$HOME/bin/" 2>/dev/null || echo "Directory exists but is empty"
else
    echo "Directory $HOME/bin does not exist"
fi
echo ""
echo "Rakudo directories:"
echo "- /opt/rakudo/bin exists: $([ -d /opt/rakudo/bin ] && echo 'yes' || echo 'no')"
if [ -d /opt/rakudo/bin ]; then
    echo "- /opt/rakudo/bin contents:"
    ls -1 /opt/rakudo/bin/ 2>/dev/null | head -10
fi
