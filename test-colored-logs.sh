#!/bin/bash

# Test script to check if Apache preserves ANSI color codes in error logs

echo "Testing Apache colored log preservation..."

# Get the correct error log path (userland Apache)
ERROR_LOG="$HOME/var/log/apache2/error.log"

# Check if the log file exists
if [ ! -f "$ERROR_LOG" ]; then
    echo "Error: Apache error log not found at $ERROR_LOG"
    echo "Make sure Apache is running and configured correctly."
    exit 1
fi

# Mark the start of our test in the log
echo "=== COLOR TEST START $(date) ===" >> "$ERROR_LOG"

# Generate some test requests that will create log entries
echo "Generating test log entries..."

# Test 1: Create a simple error by requesting a non-existent file
curl -k -s https://localhost:8443/nonexistent-file-red-test > /dev/null 2>&1

# Test 2: Try to access a forbidden area (if any)
curl -k -s https://localhost:8443/.htaccess > /dev/null 2>&1

# Test 3: Use the color-test CGI if it exists
if [ -f ~/web/test/color-test.cgi ]; then
    echo "Running color test CGI..."
    curl -k -s https://localhost:8443/web/test/color-test.cgi > /dev/null 2>&1
fi

# Wait a moment for logs to be written
sleep 2

echo "=== COLOR TEST END $(date) ===" >> "$ERROR_LOG"

echo "Test completed. Checking recent error log entries..."
echo "=============================================="

# Show the last 25 lines of the error log
tail -25 "$ERROR_LOG"

echo "=============================================="
echo "To check if color codes are preserved, look for ANSI escape sequences like:"
echo "  \\033[31m (red), \\033[32m (green), \\033[0m (reset)"
echo ""
echo "If you see raw escape codes in the output above, colors are being preserved."
echo "To view logs with actual colors, use:"
echo "  tail -f $ERROR_LOG | sed 's/\\\\x1b/\\x1b/g'"
