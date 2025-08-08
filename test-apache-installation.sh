#!/bin/bash

# Comprehensive Userland Apache Installation Test
# Tests all aspects of the userland Apache setup

echo "Userland Apache Comprehensive Test Suite"
echo "========================================"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

PASS=0
FAIL=0

# Test function
run_test() {
    local test_name="$1"
    local command="$2"
    
    echo -n "Testing $test_name... "
    
    if eval "$command" &>/dev/null; then
        echo -e "${GREEN}PASS${NC}"
        ((PASS++))
    else
        echo -e "${RED}FAIL${NC}"
        ((FAIL++))
    fi
}

# Test 1: Apache Binary
run_test "Apache binary exists" "[ -x ~/opt/apache2/bin/httpd ]"

# Test 2: Apache configuration
run_test "Apache configuration syntax" "~/opt/apache2/bin/httpd -t -f ~/etc/apache2/apache2.conf"

# Test 3: Required directories
run_test "Log directory exists" "[ -d ~/var/log/apache2 ]"
run_test "Run directory exists" "[ -d ~/var/run/apache2 ]"
run_test "Cache directory exists" "[ -d ~/var/cache/apache2 ]"

# Test 4: Apache process running
run_test "Apache process running" "pgrep -f 'httpd.*apache2.conf' > /dev/null"

# Test 5: HTTP response
run_test "HTTPS response (port 8443)" "curl -k -s https://localhost:8443/ > /dev/null"

# Test 6: SSL certificate
run_test "SSL certificate exists" "[ -f ~/etc/apache2/ssl/certs/*.crt ]"
run_test "SSL private key exists" "[ -f ~/etc/apache2/ssl/private/*.key ]"

# Test 7: Essential modules
run_test "SSL module enabled" "[ -L ~/etc/apache2/mods-enabled/ssl.load ]"
run_test "CGI module enabled" "[ -L ~/etc/apache2/mods-enabled/cgid.load ]"

# Test 8: Systemd service
run_test "Systemd service exists" "[ -f ~/.config/systemd/user/apache2.service ]"
run_test "Systemd service enabled" "systemctl --user is-enabled apache2.service > /dev/null"
run_test "Systemd service active" "systemctl --user is-active apache2.service > /dev/null"

# Test 9: PATH configuration
run_test "PATH configured in apache2.conf" "grep -q 'SetEnv PATH' ~/etc/apache2/apache2.conf"

# Test 10: Port configuration
run_test "HTTPS port 8443 configured" "grep -q 'Listen 8443' ~/etc/apache2/ports.conf"
run_test "HTTP port 8080 disabled" "! grep -q '^Listen 8080' ~/etc/apache2/ports.conf"

# Test 11: CGI PATH test (if CGI is set up)
if [ -f ~/web/test/path-test.cgi ]; then
    run_test "PATH test CGI accessible" "curl -k -s https://localhost:8443/web/test/path-test.cgi | grep -q 'PATH:'"
fi

# Test 12: Colored logs test (if color test CGI exists)
if [ -f ~/web/test/color-test.cgi ]; then
    run_test "Color test CGI accessible" "curl -k -s https://localhost:8443/web/test/color-test.cgi | grep -q 'Color Test'"
fi

# Test 13: Localhost-only vhost configuration
run_test "VirtualHost 6081 localhost-only" "grep -q '<VirtualHost localhost:6081>' ~/etc/apache2/sites-enabled/anne.conf"
run_test "Port 6081 localhost-only listen" "grep -q 'Listen localhost:6081' ~/etc/apache2/ports.conf"

echo ""
echo "Test Summary:"
echo -e "  ${GREEN}PASSED: $PASS${NC}"
echo -e "  ${RED}FAILED: $FAIL${NC}"
echo "  TOTAL: $((PASS + FAIL))"

if [ $FAIL -eq 0 ]; then
    echo -e "\n${GREEN}All tests passed! Your userland Apache installation is working correctly.${NC}"
    exit 0
else
    echo -e "\n${YELLOW}Some tests failed. Please check the configuration.${NC}"
    exit 1
fi
