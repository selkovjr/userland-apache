#!/bin/bash

# Simple CGI script to test colored stderr output
echo "Content-Type: text/html"
echo ""
echo "<html><body><h1>Color Test CGI</h1>"

# Write colored messages to stderr (which goes to Apache error log)
echo -e "\033[31m[CGI DEBUG]\033[0m Red debug message from CGI script" >&2
echo -e "\033[33m[CGI INFO]\033[0m Yellow info message from CGI script" >&2  
echo -e "\033[32m[CGI SUCCESS]\033[0m Green success message from CGI script" >&2
echo -e "\033[36m[CGI STATUS]\033[0m Cyan status message from CGI script" >&2
echo -e "\033[35m[CGI TRACE]\033[0m Magenta trace message from CGI script" >&2

echo "<p>CGI script executed successfully.</p>"
echo "<p>Check the Apache error log for colored debug messages.</p>"
echo "<p>Log location: ~/var/log/apache2/error.log</p>"
echo "</body></html>"
