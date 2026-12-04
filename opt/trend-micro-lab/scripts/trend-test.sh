#!/bin/bash
set -euo pipefail
#set -x
# CHANGELOG #############################################################################
# USER-ID  - DATE     - ACTIVITY / COMMENT                         STATE                #
# d020942  - 25052023 - first version                                                   # 
# d020942  - 07082023 - current incl. checks/tests:                                     #
# 			 start/stop and restart ds_agent-service      			#
# 			 OAS Eicar tests: cp and mv                    			#
# 			 ODS Eicar tests: manually triggered           			#
# 			 ODS Eicar tests: scheduled scan               			#
# 			 DAT-update                                    			#
#                        Performance tests: CPU and Load while OAS                      #
#                        Policy change                                                  #  
#                        Agent upgrade                                                  #
#                        ds_agent reset                                                 #
#                        SAP scanner activation incl.  AM-Driver getting offline test   #
#                        Abnormal increases in disk space                               #
#                        Memory usage                                                   #
#                      - not yet incl. checks/tests                                     #
#                        Network traffic anomalies                                      #
#                        Simulating system reboot                                       #
# d020942  - 14092023  - Debian Systems supported, now                                  #
# d020942  - 24102023  - adjusted script and deployment-scripts to support check of     #
#			 Digital Signitature for downloads from Trend                   #
# d020942  - 07112023  - incl. add. com.-trigger after ODS trigger                      #
# d020942  - 09112023  - incl. creation of log-file trend-test.log                      #
# d020942  - 16112023  - adjusted disk-usage check on debian systems                    #
# d020942  - 17112023  - Deploymentscripts now support Digital Signature check          #
#                        therfor run trust_cert.sh to Import required public key        #
# d020942  - 17112023  - changed script-usage and introduced the following options      #
#                        script has to be started with the following options:           #
#                        -v <Agent Version to be tested>                                #
#                        -c <DSM console>                                               #
# d020942  - 23112023  - incl. file-creation and reading to perf-OAS-test.sh            #
#                        and reduced test-loops from 3 to 2                             #
# d020942  - 24112023  - increased number of dd-processes to (number of CPUs - 1)       #
#                        to get more comparable results                                 #
# d020942  - 29112023  - incl. CTRL-C trapping function to stop started sub-processes   #
# d020942  - 05032024  - incl. testing on Vision1                                       #
# d020942  - 29072024  - changed version-check. now 5 digits are allowed                #
# i830864  - 08042026  - mount_source_DIR was replaced with prepare_source_DIR          #
# i830864  - 10042026  - instead of mounting /mnt/install, it downloads files from REPO #
# i830864  - 10042026 - install_agent() no longer cd $AV_PATH and run local ./script.sh #
# i830864  - 10042026 - now runs the deployment scripts in the downloaded location using#
#                     - bash "$RUN_BASE/$DEPL_SCRIPT_TEST" -v "$AG_VERSION"             #
#                     - bash "$RUN_BASE/$DEPL_SCRIPT_DEF"                               #
# i830864  - 11042026 - upgrade_test() now run the test deployment script from RUN_BASE # 
# i830864  - 14042026 - new prepare_source_DIR() check required files exist after DL    #
# i830864  - 14042026 - change to chmod +x on the downloaded shell scripts              #
# i830864  - 18052026 - change policy ID to ID=958 'Test_GCS_Linux'                     #
#########################################################################################
# RECOMMENDATIONS #######################################################################
# - sysstat has to be installed                                                         #
#########################################################################################
# HOW TO USE ############################################################################
# 1. used scripts and files								#
# - trend-test.sh          								#
#	Test-script to be started							#
#	usage: ./trend-test.sh -v <Agent Version to be tested> -c <DSM console>         #
#	---> different Limits can be set for allowed CPU-usage; Disk_usage, etc.	# 
#	---> ls0110:/sapmnt/av share used to download Eicar-files for testing		# 
# - AgentDeploymentScript_ag_version_CLO_tests.sh					#
# 	Deployment-script to install trend-version to be tested on CloudOne		#
# - AgentDeploymentScript_ag_version_CLA_tests.sh					#
# 	Deployment-script to install trend-version to be tested on Classic/AWS		#
# - AgentDeploymentScript_CO_GCS_TEST-AV_Linux_Server_default.sh 			#
# 	Deployment-script to install current default agent-version on CloudOne		#
# - AgentDeploymentScript_CA_AV-Test_Linux_Server_default.sh 				#
# 	Deployment-script to install current default agent-version on Classic/AWS	#
# - perf-OAS-test.sh									#	
# 	script to execute performance-test						#
# - Perf-test-Cont-DIR									#	
# 	data used for performance-test							#		
# 2. Files created while running script							#	
# - ./trend-test.log							                #	
# - /var/tmp/<hostname>-perf-test.txt							#	
# 	log-files of running performance-tests         		  			#
# 		perf-test.txt		while 1. test              			#
# 		perf-test.txt_1		after 1. test             			#
# 		perf-test.txt_stress	after stress-test       			#
# - /var/tmp/<hostname>-perf-test.txt							#	
# 	performance test results							#	
# - /var/tmp/sar.sar and /var/tmp/sar.sar_1						#	
# 	sar-files used to collect CPU and RAM usage data				#
# 		sar.sar		1. performance-test                    			#
# 		sar.sar_1	2. performance-test (stress)           			#
# 3. run test again after 1 or 2 days to check DAT-updates incl. in Testing Step 1.     # 
#########################################################################################
# TESTING-STEPS #########################################################################
#  1. show current installation, incl. the DAT-update test (see HOW TO USE)             #
#  2. remove current ds_agent 								#
#  3. run install test by installing ds_agent test-version             			#
#  4. remove installed ds_agent 							#
#  5. install default agent version  				 			#
#  6. run upgrade test by upgrading to ds_agent test-version       			# 
#  7. run agent stop/start and restart tests                       			# 
#  8. set policy for tests      							#
#  9. run OAS Eicar test	 	     						#
# 10. run performance test    								#
# 11. start processes to increase the system-load 					#
# 12. run performance test under add. load				 		#
# 13. stop processes to increase the system-load 					# 
# 14. run manual ODS test    								#
# 15. run policy-change test    							#
# 16. run agent reset and activation test						#
# 17. run test to enable SAP-scanner and test for "AM going offline" issue              #
# 18. show summery of the results					                #
#########################################################################################
#
# test Trend Micro ds_agent                           
#########################################################################################
AG_VERSION=""
DSM=""

show_usage() {
        echo "Usage: $0 [option] {-h|-v|-c}"
        echo " -h   show usage/help"
        echo " -v   Agent-Version e.g. 20.0.0.8137"
        echo " -c   Deep Security Console DSM"
        echo "  CLO = CloudOne"
        echo "  CLA = Classic AWS"
        echo "  VI1 = Vision1"
}

while getopts "h?v:c:" opt; do
        case "$opt" in
        h|\?)
                show_usage
                exit 0
                ;;
        v)
                if [[ ! "$OPTARG" =~ ^[0-9]{1,2}\.[0-9]+\.[0-9]+\.[0-9]{1,5}$ ]]; then
                        echo "Version number has wrong format"
                        show_usage
                        exit 12
                fi
                AG_VERSION=$OPTARG
                echo "AG_VERSION: $AG_VERSION"
                ;;
        c)
                if [[ ! "$OPTARG" = 'CLO' ]] && [[ ! "$OPTARG" = 'CLA' ]] && [[ ! "$OPTARG" = 'VI1' ]]; then
                        echo "No or wrong DSM name provided"
                        show_usage
                        exit 14
                fi
                DSM=$OPTARG
                echo "DSM: $DSM"
                ;;
        *)
                show_usage
                exit 1
        esac
done

if [ -z "$AG_VERSION" ]; then
        echo "No Version number provided"
        show_usage
        exit 11
fi
if [ -z "$DSM" ]; then
        echo "DSM console name not provided"
        show_usage
        exit 13
fi
#########################################################################################

LOG='./trend-test.log'
if [ -f "$LOG" ]; then
        mv "$LOG" "$LOG.$(date '+%Y%m%d')"
fi

exec 3>&1 4>&2
trap 'exec 2>&4 1>&3' 0 1 2 3
exec 1>"$LOG" 2>&1

pkill -f "tail -f $LOG" >/dev/null 2>&1 || true
tail -f "$LOG" 1>&3 &

ECHO=$(which echo)
CMD_ECHO="$ECHO -e"
PERF_TEST="perf-OAS-test.sh"
HOST=$(hostname)
PERF_LOG="/var/tmp/${HOST}-perf-test.txt"
rm -f "$PERF_LOG"

RESULTS_FILE="${TM_RESULTS_FILE:-$(pwd)/results.tsv}"
mkdir -p "$(dirname "$RESULTS_FILE")"
rm -f "$RESULTS_FILE"
touch "$RESULTS_FILE"

record_result() {
        local test_name="$1"
        local test_result="$2"
        echo -e "${test_name}\t${test_result}" >> "$RESULTS_FILE"
}

index () {

trap ctrl_c INT

echo "===> Tests will run for Installation on $DSM Console"

TEST_DIR="/informix"
if [ ! -d "$TEST_DIR" ]; then
 mkdir "$TEST_DIR"
fi
ODS_TEST_DIR="/informix/ODS_test"
if [ ! -d "$ODS_TEST_DIR" ]; then
 mkdir "$ODS_TEST_DIR"
fi
SOURCE_PATH=$(dirname "$0")
AV_PATH=$(cd "$SOURCE_PATH" && pwd)
echo "$(date)"

FILE_BASE_URL="https://repo.eu-de-1.cloud.sap/cookbook-binaries/security/cis/tm"
REPO_BASE="/opt/trend_micro_repo"
RUN_BASE="$REPO_BASE"
EICAR_PATH="$REPO_BASE/scripts"
PERF_TEST="$REPO_BASE/scripts/perf-OAS-test.sh"

DEPL='0'
PO_CURR_ID=""
PO_CURR_NAME=""
AM_DR='0'
SAP='0'
AGENT=""
DAT_VERSION=""
DAT_DATE=""
INS_RES=""
DS_US_RES=""
AG_UP_RESULT=""
AGT_R=""
OAS_RESULT=""
ODS_RESULT=""
PERF_RESULT=""
PERF_STRESS_RESULT=""
PO_CHANGE_RESULT=""
SAP_ACT_R=""
RES_ACT_RES=""

if [ "$DSM" = CLO ]; then
 ACTIVATIONURL='dsm://agents.workload.de-1.cloudone.trendmicro.com:443/'
 DEPL_SCRIPT_DEF="AgentDeploymentScript_CO_GCS_TEST-AV_Linux_Server_default.sh"
 DEPL_SCRIPT_TEST="AgentDeploymentScript_ag_version_digsig_CLO_tests.sh"
 AG_TEST_VERSION="$AG_VERSION"
 group_id="${TM_GROUP_ID:-}"
 policy_id="${TM_POLICY_ID:-}"
 policy_id_test='103'
 policy_id_sap='2113'
 tenant_id="${TM_TENANT_ID:-}"
 token="${TM_TOKEN:-}"
fi

if [ "$DSM" = CLA ]; then
 ACTIVATIONURL='dsm://DSM-POC-SAP-DSMELB-1V88INY3MOQ9D-465374851.eu-central-1.elb.amazonaws.com:443/'
 DEPL_SCRIPT_DEF="AgentDeploymentScript_CA_AV-Test_Linux_Server_default.sh"
 DEPL_SCRIPT_TEST="AgentDeploymentScript_ag_version_digsig_CLA_tests.sh"
 AG_TEST_VERSION="$AG_VERSION"
 group_id="${TM_GROUP_ID:-161}"
 policy_id="${TM_POLICY_ID:-252}"
 policy_id_test='3'
 policy_id_sap='254'
fi

if [ "$DSM" = VI1 ]; then
 ACTIVATIONURL='dsm://agents.workload.ca-1.cloudone.trendmicro.com:443/'
 DEPL_SCRIPT_DEF="AgentDeploymentScript_V1_Test_GCS-AV_Linux_Server_default.sh"
 DEPL_SCRIPT_TEST="AgentDeploymentScript_ag_version_digsig_V1_tests.sh"
 AG_TEST_VERSION="$AG_VERSION"
 group_id="${TM_GROUP_ID:-}"
 policy_id="${TM_POLICY_ID:-}"
 policy_id_test='4'
 policy_id_sap='68'
 tenant_id="${TM_TENANT_ID:-}"
 token="${TM_TOKEN:-}"
fi

if [ "$DSM" = "CLO" ] || [ "$DSM" = "VI1" ]; then
 if [ -z "$tenant_id" ] || [ -z "$token" ] || [ -z "$policy_id" ]; then
  echo "ERROR: Required Jenkins credentials (TM_TENANT_ID, TM_TOKEN, TM_POLICY_ID) are missing for $DSM"
  exit 15
 fi
fi

CPU_U_LIMIT_1='50'
CPU_U_LIMIT_2='10'
RAM_U_LIMIT_1='5000'
RAM_U_LIMIT_2='1000'

AG_DIR='/opt/ds_agent'
OPT_DIR='/opt'
VAR_DIR='/var/opt/ds_agent'
VAR_OPT_DIR='/var/opt'

DS_OPT_LIMIT='500000'
DS_VAR_LIMIT='500000'

PERF_RAN='0'
}
###########################################################################

ctrl_c() {
    echo "script stopping while CTRL-C command"
    echo "killing all remaining started sub-processes"
    pkill -f perf-OAS-test.sh || true
    pkill -f "dd if=/dev/zero" || true
    pkill -f "sar.sar" || true
}

sysstat_check () {
if ! which sar >/dev/null 2>&1; then
 echo 'sysstat seems not to be installed'
 echo 'sysstat required for performance-tests,please install'
fi
}

info_dsm_cla () {
        echo '[INFO] Not allowed to activate Agent on/from Client on CLA'
        echo '---> If you want to reset Agent either, please do it manually !'
}

check_user () {
        USER_ID=$(id)
        USER=$(id | awk '{print $1}' | awk -F"(" '{print $2}'  | awk -F")" '{print $1}')
        if [ "$USER" != "root" ]; then
         echo "You have to start script as user \"root\" !"
         exit 1
        fi
}

check_system () {
        HOST=$(hostname)
        OS_ID=$(grep "ID=" /etc/os-release | grep -v "_ID" | awk -F"=" '{print $2}' | sed 's/\"//g' | awk -F"_" '{print $1}')
        if [ "$OS_ID" = "sles" ] || [ "$OS_ID" = "sles_sap" ]; then
         OS="SLES"
         VERSION_ID=$(grep VERSION_ID /etc/os-release | head -1 |  awk -F"\"" '{print $2}' | awk -F"." '{print $1}')
         PATCHLEVEL=$(grep VERSION_ID /etc/os-release | head -1 |  awk -F"\"" '{print $2}' | awk -F"." '{print $2}')
         VERSION=$(grep VERSION /etc/os-release | head -1 |  awk -F"\"" '{print $2}')
        fi
        if [ "$OS_ID" = "rhel" ]; then
         OS="RedHat"
         VERSION_ID=$(grep VERSION /etc/os-release | head -1 |  awk -F"\"" '{print $2}' | awk -F"." '{print $1}')
         PATCHLEVEL=$(grep VERSION /etc/os-release | head -1 |  awk -F"\"" '{print $2}' | awk -F"." '{print $2}' | awk '{print $1}')
         VERSION=$(grep VERSION /etc/os-release | head -1 |  awk -F"\"" '{print $2}')
         VERSIONS="$VERSION_ID"
        fi
        if [ "$OS_ID" = "ubuntu" ]; then
         OS="Ubuntu"
         VERSION_ID=$(grep VERSION_ID /etc/os-release | head -1 |  awk -F"\"" '{print $2}')
         PATCHLEVEL=$(grep VERSION_ID /etc/os-release | head -1 |  awk -F"\"" '{print $2}' | awk -F"." '{print $2}')
         VERSIONC=$(grep VERSION_ID /etc/os-release |  awk -F"\"" '{print $2}' | sed 's/\.//g')
         VERSION=$(grep VERSION /etc/os-release | head -1 |  awk -F"\"" '{print $2}')
        fi
        if [ "$OS_ID" = "debian" ]; then
         OS="Debian"
         VERSION_ID=$(grep VERSION_ID /etc/os-release | head -1 |  awk -F"\"" '{print $2}' | awk -F"." '{print $1}')
        fi
        if [ "$OS_ID" = "centos" ]; then
         OS="CentOS"
         VERSION_ID=$(grep VERSION_ID /etc/os-release |  awk -F"\"" '{print $2}')
        fi
        if [ "$OS" = "Ubuntu" ] || [ "$OS" = "Debian" ]; then
         DS_AGENT='ds-agent'
         PM="dpkg"
         PMQ="dpkg -l"
         PMQA="dpkg -l"
         PMR="dpkg --force-all --purge"
         PMRN="dpkg --force-all --purge"
        else
         DS_AGENT='ds_agent'
         PM="rpm"
         PMQ="rpm -q"
         PMQA="rpm -qa"
         PMR="rpm -e"
         PMRN="rpm -e --noscripts --nodeps"
         PMR_PREUN="rpm -e --nopreun"
        fi
        echo "Hostname: $HOST"
        OSVERSION="$OS ${VERSION:-$VERSION_ID}"
        echo "OS-release:       $OSVERSION"
        CPU_N=$(nproc --all)
        echo "CPUs:             $CPU_N"
        RAM_K=$(grep MemTotal /proc/meminfo | awk '{print $2}')
        RAM=$((RAM_K / 1000000))
        echo "RAM:              $RAM GB"
}

import_trend_gpg_key () {
    echo -e "\n# Import Trend Micro RPM/DEB public signing key:"
    RAW_KEY="$RUN_BASE/3trend_public.raw"
    KEY_FILE="$RUN_BASE/RPM-GPG-KEY-CodeSign"
    rm -f "$RAW_KEY" "$KEY_FILE"

    if [ -f "$AV_PATH/RPM-GPG-KEY-CodeSign" ]; then
        cp "$AV_PATH/RPM-GPG-KEY-CodeSign" "$RAW_KEY"
    elif [ -f "$AV_PATH/3trend_public.asc" ]; then
        cp "$AV_PATH/3trend_public.asc" "$RAW_KEY"
    elif curl -fsL "$FILE_BASE_URL/RPM-GPG-KEY-CodeSign" -o "$RAW_KEY" 2>/dev/null; then
        echo "Downloaded RPM-GPG-KEY-CodeSign from internal repo."
    elif curl -fsL "$FILE_BASE_URL/scripts/3trend_public.asc" -o "$RAW_KEY" 2>/dev/null; then
        echo "Downloaded 3trend_public.asc from internal repo."
    else
        echo "Extracting 3trend_public.asc from internal repo agent archive..."
        TMP_ZIP="$RUN_BASE/tm-key-extract.zip"
        if curl -fsL "$FILE_BASE_URL/Agent-SuSE_15-20.0.1-4540.x86_64.zip" -o "$TMP_ZIP" \
           && unzip -p "$TMP_ZIP" 3trend_public.asc > "$RAW_KEY" 2>/dev/null; then
            rm -f "$TMP_ZIP"
        else
            rm -f "$TMP_ZIP" "$RAW_KEY"
            echo "ERROR: Could not obtain Trend Micro public signing key."
            exit 1
        fi
    fi

    if [ ! -s "$RAW_KEY" ]; then
        echo "ERROR: Extracted Trend Micro public key file is empty."
        exit 1
    fi

    if grep -q "BEGIN PGP PUBLIC KEY BLOCK" "$RAW_KEY"; then
        cp "$RAW_KEY" "$KEY_FILE"
    else
        gpg --enarmor < "$RAW_KEY" | sed 's/ARMORED FILE/PUBLIC KEY BLOCK/g' > "$KEY_FILE"
    fi

    if [ "$OS" = "Ubuntu" ] || [ "$OS" = "Debian" ]; then
        mkdir -p /usr/share/keyrings
        gpg --batch --yes --dearmor -o /usr/share/keyrings/trendmicro-ds-agent.gpg "$KEY_FILE" >/dev/null 2>&1 || apt-key add "$KEY_FILE" >/dev/null 2>&1 || true
    else
        rpm --import "$KEY_FILE"
        if [ "$OS" = "RedHat" ] && [ "${VERSION_ID%%.*}" -ge 9 ]; then
            if command -v update-crypto-policies >/dev/null 2>&1; then
                CURRENT_POLICY=$(update-crypto-policies --show || true)
                if [[ "$CURRENT_POLICY" == "DEFAULT" ]]; then
                    echo "Enabling DEFAULT:SHA1 crypto policy on RHEL $VERSION_ID for Trend Micro RPM signature verification..."
                    update-crypto-policies --set DEFAULT:SHA1
                fi
            fi
        fi
    fi

    rm -f "$RAW_KEY"
    echo "Trend Micro GPG public key imported successfully."
}

prepare_source_DIR () {
    $CMD_ECHO "\n# Prepare source files from internal repository:"

    if ! command -v curl >/dev/null 2>&1; then
        echo "curl is not installed. Please install curl first."
        exit 1
    fi

    mkdir -p "$RUN_BASE"
    mkdir -p "$EICAR_PATH"

    download_file() {
        SRC_URL="$1"
        DEST_FILE="$2"

        echo "Downloading $(basename "$DEST_FILE") ..."
        if ! curl -fL "$SRC_URL" -o "$DEST_FILE"; then
            echo "Failed to download: $SRC_URL"
            exit 1
        fi
    }

    download_file "$FILE_BASE_URL/$DEPL_SCRIPT_DEF" "$RUN_BASE/$DEPL_SCRIPT_DEF"
    download_file "$FILE_BASE_URL/$DEPL_SCRIPT_TEST" "$RUN_BASE/$DEPL_SCRIPT_TEST"
    download_file "$FILE_BASE_URL/scripts/eicar_com.zip" "$EICAR_PATH/eicar_com.zip"
    download_file "$FILE_BASE_URL/scripts/perf-OAS-test.sh" "$EICAR_PATH/perf-OAS-test.sh"

    chmod +x "$RUN_BASE/$DEPL_SCRIPT_DEF"
    chmod +x "$RUN_BASE/$DEPL_SCRIPT_TEST"
    chmod +x "$PERF_TEST"

    if [ ! -f "$RUN_BASE/$DEPL_SCRIPT_DEF" ]; then
        echo "Missing deployment script: $RUN_BASE/$DEPL_SCRIPT_DEF"
        exit 1
    fi

    if [ ! -f "$RUN_BASE/$DEPL_SCRIPT_TEST" ]; then
        echo "Missing deployment script: $RUN_BASE/$DEPL_SCRIPT_TEST"
        exit 1
    fi

    if [ ! -f "$EICAR_PATH/eicar_com.zip" ]; then
        echo "Missing EICAR file: $EICAR_PATH/eicar_com.zip"
        exit 1
    fi

    if [ ! -f "$PERF_TEST" ]; then
        echo "Missing perf test file: $PERF_TEST"
        exit 1
    fi

    import_trend_gpg_key

    echo "Source files prepared successfully."
}

remove_agent () {
        echo 'Remove ds_agent'
        systemctl stop ds_agent >/dev/null 2>&1 || true
        sleep 10
        $PMR $DS_AGENT >/dev/null 2>&1 || true
        sleep 10
        if $PMQ $DS_AGENT >/dev/null 2>&1; then
         echo "---> ds_agent was not removed"
        else
         echo "---> ds_agent was removed"
        fi
}

install_agent () {
        echo "Install ds_agent"

        INSTALL_RC=0
        if [ "$IS" = 1 ]; then
                DEPLOY_SCRIPT="$RUN_BASE/$DEPL_SCRIPT_TEST"
                bash "$DEPLOY_SCRIPT" -v "$AG_VERSION" || INSTALL_RC=$?
        else
                DEPLOY_SCRIPT="$RUN_BASE/$DEPL_SCRIPT_DEF"
                bash "$DEPLOY_SCRIPT" || INSTALL_RC=$?
        fi

        if [ "$INSTALL_RC" -ne 0 ]; then
                echo "Deployment script failed with exit code $INSTALL_RC"
                if [ "$IS" = 1 ]; then
                        record_result installation FAIL
                        record_result disk_usage FAIL
                        exit "$INSTALL_RC"
                else
                        return "$INSTALL_RC"
                fi
        fi

        sleep 30
        show_installation_details
}

policy_check () {
        echo "# Check for current policy"
        PO_CURR_NAME=$(/opt/ds_agent/sendCommand --get GetConfiguration | grep SecurityProfile | sed -e 's/ /\n/g' | grep name | awk -F"'" '{print $2}' || true)
        PO_CURR_ID=$(/opt/ds_agent/sendCommand --get GetConfiguration | grep SecurityProfile | sed -e 's/ /\n/g' | grep id | awk -F"'" '{print $2}' || true)
        echo -e "current Policy Name = $PO_CURR_NAME"
        echo -e "current Policy ID = $PO_CURR_ID"
}

policy_set_for_tests () {
        echo -e "\n# Set policy for Tests"
        policy_check
        try='1'
        while [ "$PO_CURR_ID" != "$policy_id" ]; do
                echo "---> required policy is not set"
                /opt/ds_agent/dsa_control -m "policyid:$policy_id" || true
                sleep 60
                policy_check
                try=$((try + 1))
                if [ "$try" -ge 10 ]; then
                 echo "---> required policy is could not be set"
                 exit 1
                fi
        done
}

sap_scanner_check () {
        echo -e "\n# Check if SAP scanner is enabled/active"
        if /opt/ds_agent/sendCommand --get GetConfiguration 2>/dev/null | grep Feature | grep state | grep SAP | grep "state='1'" >/dev/null 2>&1; then
         SAP="1"
         SAP_R="SAP-scanner     ---> enabled"
         SAP_FN=$(/opt/ds_agent/sendCommand --get GetConfiguration 2>/dev/null | grep 'Feature' | grep SAP | awk -F"filename='" '{print $2}' | awk -F"'" '{print $1}' | head -1 || true)
         echo "$SAP_R"
         echo "$SAP_FN"
        else
         SAP="0"
         SAP_R="SAP-scanner     ---> not enabled"
         echo "$SAP_R"
         echo ""
        fi
}

ds_agent_check () {
        echo -e "\nCheck ds_agent status"
        DS="1"
        for ((i=0; i<2; i++)); do
                if ! systemctl status ds_agent 2>/dev/null | grep -q 'Active: active (running)'; then
                 echo "---> ds_agent is not active and running"
                 DS="1"
                 echo "restart ds_agent"
                 systemctl restart ds_agent || true
                 sleep 5
                else
                 echo "---> ds_agent is active and running"
                 DS="0"
                 break
                fi
        done
}

running_processes () {
        RP=$(ps -aux | grep -v grep | egrep -i 'ds_agent|ds_am|ds_kproc|ds_kmemcg' | wc -l || true)
        echo "---> $RP processes are running"
}

check_log_for_eicar () {
        EIC_LOG=$(grep eicar /var/opt/ds_agent/diag/ds_am.log || true)
        echo "$EIC_LOG"
}

end_stress () {
        echo -e "\n# End stressing system"
        pkill -f "dd if=/dev/zero" || true
}

stress_system () {
        echo -e "\n# Start stressing system by starting n (number of CPUs - 1) dd processes:"
        CPUS=$(nproc)
        if [ "$CPUS" -le '1' ]; then
         CPUS_T='1'
        else
         CPUS_T=$((CPUS - 1))
        fi
        RAMS=$(grep MemTotal /proc/meminfo | awk '{print $2}')
        RAMS_T=$((RAMS / 2))
        RAMS_TT=$((RAMS_T / CPUS_T))
        echo "$RAMS_TT"
        for ((i=0; i<"$CPUS_T"; i++)); do
                dd if=/dev/zero of=/dev/null bs="${RAMS_TT}k" &
        done
}

agent_restart_test () {
        sleep 60
        echo -e "\n# Start Agent Restart tests:"
        AGT="0"
        ds_agent_check
        if [ "$DS" -eq 0 ]; then
         running_processes
         RP_S="$RP"
        else
         echo "---> ds_agent is not active and running"
         record_result restart FAIL
         exit 1
        fi
        echo -e "\nStop ds_agent : systemctl stop ds_agent"
        systemctl stop ds_agent || true
        sleep 30
        running_processes
        if [ "$RP" -eq 0 ]; then
         echo '---> ok !'
        else
         echo '---> ds_agent not stopped !'
         echo 'running processes:'
         echo "$RP"
         AGT="1"
        fi
        echo -e "\nStart ds_agent : systemctl start ds_agent"
        systemctl start ds_agent || true
        sleep 30
        running_processes
        if [ "$RP" -ge "$RP_S" ]; then
         echo '---> ok !'
        else
         echo '---> ds_agent not started !'
         AGT="1"
        fi
        echo -e "\nRestart ds_agent : systemctl restart ds_agent"
        systemctl restart ds_agent || true
        sleep 30
        running_processes
        if [ "$RP" -ge "$RP_S" ]; then
         echo '---> ok !'
        else
         echo '---> ds_agent not started !'
         AGT="1"
        fi
        echo -e "\nStop ds_agent : service stop ds_agent"
        service ds_agent stop || true
        sleep 30
        running_processes
        if [ "$RP" -eq 0 ]; then
         echo '---> ok !'
        else
         echo '---> ds_agent not stopped !'
         echo 'running processes:'
         echo "$RP"
         AGT="1"
        fi
        echo -e "\nStart ds_agent : service start ds_agent"
        service ds_agent start || true
        sleep 30
        running_processes
        if [ "$RP" -ge "$RP_S" ]; then
         echo '---> ok !'
        else
         echo '---> ds_agent not started !'
         AGT="1"
        fi
        echo -e "\nRestart ds_agent : service restart ds_agent"
        service ds_agent restart || true
        sleep 30
        running_processes
        if [ "$RP" -ge "$RP_S" ]; then
         echo '---> ok !'
        else
         echo '---> ds_agent not started !'
         AGT="1"
        fi
        if [ "$AGT" -ne 0 ] ; then
         AGT_R="ds_agent restart-test   ---> FAILED"
         record_result restart FAIL
        else
         AGT_R="ds_agent restart-test   ---> OK"
         record_result restart PASS
        fi
        echo "$AGT_R"
}

eicar_OAS_test () {
        $CMD_ECHO "\n# Run eicar test:"
        echo "Check if OAS is enabled"
        OAS_RES='0'
        policy_check
        if [ "$PO_CURR_ID" != "$policy_id" ]; then
         echo "---> Current Policy is not the required Test-Perf policy"
         echo "---> not able to perform OAS-Tests"
         OAS_RES='1'
         record_result oas FAIL
         return 1
        fi
        OAS=$(/opt/ds_agent/dsa_query -c "GetComponentInfo" "AM*" | grep mode | awk -F': ' '{print $2}' || true)
        if [ "$OAS" = on ]; then
         OAS_ST="OAS is enabled                 ---> OK"
         echo "$OAS_ST"
         cd "$ODS_TEST_DIR"
         if [ ! -f eicar.com ]; then
          if [ ! -f eicar_com.zip ]; then
           cp "$EICAR_PATH/eicar_com.zip" . 1>/dev/null
          fi
          unzip -o eicar_com.zip 1>/dev/null
         fi
         sleep 5
         if ! ls -l eicar.com >/dev/null 2>&1; then
          echo "---> seems, eicar was detected and deleted"
          echo "---> seems, $ODS_TEST_DIR is not excluded from OAS"
          OAS_RES='1'
         fi
        else
         OAS_ST="OAS is not enabled     ---> Disabled"
         echo "$OAS_ST"
         OAS_RES='1'
        fi
        echo -e "\n# Copy eicar.com to /eicar.com"
        cd "$ODS_TEST_DIR"
        cp eicar.com /eicar.com 1>/dev/null 2>&1 || true
        sleep 5
        if ls -l /eicar.com >/dev/null 2>&1; then
         echo "eicar.com not detected ---> Failed"
         EIC_OAS_CP_TEST="cp-test: eicar.com not detected ---> FAILED"
         OAS_RES='1'
        else
         echo "eicar.com was deleted ---> Ok"
         EIC_OAS_CP_TEST="cp-test: eicar.com was deleted ---> OK"
         rm -rf /eicar.com >/dev/null 2>&1 || true
        fi
        echo "# Move eicar.com to /eicar.com"
        mv eicar.com /eicar.com 1>/dev/null 2>&1 || true
        DF_ODS_TEST_DIR=$(df -h "$ODS_TEST_DIR" | tail -1 | awk '{print $1}')
        DF_ROOT=$(df -h / | tail -1 | awk '{print $1}')
        sleep 5
        if ls -l /eicar.com >/dev/null 2>&1; then
         if [ "$DF_ODS_TEST_DIR" = "$DF_ROOT" ]; then
          echo "---> eicar.com not detected, cause $DF_ODS_TEST_DIR and $DF_ROOT are on same File-system"
          echo "eicar.com not detected ---> check not possible"
          EIC_OAS_MV="mv-test: eicar.com not ---> check not possible"
         else
          echo "eicar.com not detected ---> Failed"
          EIC_OAS_MV="mv-test: eicar.com not detected ---> FAILED"
          OAS_RES='1'
          rm -rf /eicar.com >/dev/null 2>&1 || true
         fi
        else
         echo "eicar.com was deleted ---> OK"
         EIC_OAS_MV_TEST="mv-test: eicar.com not detected ---> OK"
        fi
        check_log_for_eicar
        if [ "$OAS_RES" = 1 ]; then
         OAS_RESULT="OAS Tests          ---> FAILED"
         record_result oas FAIL
        else
         OAS_RESULT="OAS Tests          ---> OK"
         record_result oas PASS
        fi
}

prepare_for_ODS_test () {
        echo -e "\n# Prepare $ODS_TEST_DIR for scheduled ODS via policy:"
        ODS_PREP_RES='0'
        policy_check
        if [ "$PO_CURR_ID" != "$policy_id" ]; then
         echo "---> Current Policy is not the required Test-Perf policy"
         echo "---> not able to perform ODS_tests"
         ODS_PREP_RES='1'
         return 1
        fi
        cd "$ODS_TEST_DIR"
        if [ ! -f eicar.com ]; then
         if [ ! -f eicar_com.zip ]; then
          cp "$EICAR_PATH/eicar_com.zip" . >/dev/null 2>&1
         fi
         unzip -o eicar_com.zip 1>/dev/null
         sleep 5
         if ! ls -l eicar.com >/dev/null 2>&1; then
          echo "---> seems, eicar was detected and deleted"
          echo "---> seems, $ODS_TEST_DIR is not excluded from OAS !"
          ODS_PREP_RES='1'
         else
          echo "eicar.com in $ODS_TEST_DIR prepared and waiting for ODS ---> Ok"
         fi
        fi
}

run_ODS_test () {
        echo -e "\n# Run manual ODS test:"
        ODS_RES='0'
        policy_check
        if [ "$PO_CURR_ID" != "$policy_id" ]; then
         echo "---> Current Policy is not the required Test-Perf policy"
         echo "---> not able to perform ODS_tests"
         ODS_RES='1'
         record_result ods FAIL
         return 1
        fi
        mkdir -p "$ODS_TEST_DIR"
        cd "$ODS_TEST_DIR"
        rm -rf eicar* >/dev/null 2>&1 || true
        cp "$EICAR_PATH/eicar_com.zip" .
        unzip -o eicar_com.zip 1>/dev/null
        sleep 5
        if ! ls eicar.com >/dev/null 2>&1; then
         echo "---> seems,  eicar was detected and deleted"
         echo "---> seems, $ODS_TEST_DIR is not excluded from OAS"
         check_log_for_eicar
         ODS_RES='1'
        else
         echo -e "---> eicar.com in $ODS_TEST_DIR prepared and waiting for ODS-task"
         echo -e "Trigger manual ODS-Scan\n"
         /opt/ds_agent/dsa_control -m "AntiMalwareManualScan:true" 1>/dev/null || true
         sleep 5
         /opt/ds_agent/dsa_control -m 1>/dev/null || true
         echo "$(date)"
         try='1'
         while [ "$try" -le 10 ]; do
                if ! ls "$ODS_TEST_DIR/eicar.com" >/dev/null 2>&1; then
                 echo "---> seems, eicar was detected and deleted ---> Ok"
                 EIC_ODS_TEST="eicar was detected and deleted ---> OK"
                 ODS_RES='0'
                 break
                else
                 echo "---> eicar was not detected"
                 echo "wait 60 s and check again"
                 EIC_ODS_TEST="eicar was not detected and deleted ---> FAILED"
                 ODS_RES='1'
                fi
                sleep 60
                try=$((try + 1))
         done
        fi
        echo "$(date)"
        if [ "$ODS_RES" != 0 ]; then
         echo "---> ODS Test        ---> Failed"
         ODS_RESULT="ODS Test           ---> FAILED"
         record_result ods FAIL
        else
         echo "---> ODS Test    ---> Ok"
         ODS_RESULT="ODS Tests          ---> OK"
         record_result ods PASS
        fi
}

show_installed_versions () {
        echo -e "\n# Check installed version:"
        RPM=$($PMQA | grep "$DS_AGENT" || true)
        echo "RPM:                      $RPM"
        if [ -f /opt/ds_agent/ext/am.dse.version ]; then
                AGENT=$(awk '{print $2}' /opt/ds_agent/ext/am.dse.version)
        else
                echo "/opt/ds_agent/ext/am.dse.version does not exist"
                AGENT=$(rpm -q ds_agent 2>/dev/null | awk -F 't-' '{print $2,$3}' | awk '{print $1}' || true)
        fi
        echo "Agent:                    $AGENT"
        if [ -f /var/opt/ds_agent/diag/ds_am.log ]; then
                DAT_VERSION=$(grep -i pattern /var/opt/ds_agent/diag/ds_am.log | grep 'bm_load_pattern done' | tail -1 | awk -F'ver=' '{print $2}' | awk '{print $1}' || true)
        else
                echo "/var/opt/ds_agent/diag/ds_am.log does not exist"
        fi
        if [ -d /var/opt/ds_agent/patterns ]; then
                DAT_DATE_U=$(stat -c %Y /var/opt/ds_agent/patterns)
                DAT_DATE=$(stat -c %y /var/opt/ds_agent/patterns)
                DAT_DATE_YMD=$(echo "$DAT_DATE" | awk -F'.' '{print $1}')
                echo "Last Pattern Update:  $DAT_DATE_YMD"
                DATE_U=$(date +%s)
                DIFF_DAYS=$(( (DATE_U - DAT_DATE_U) / 86400 ))
                echo "---> Last DAT-update: $DIFF_DAYS days go"
                if [ "$DIFF_DAYS" -lt 2 ]; then
                        echo "DAT-update is working ---> Ok"
                else
                        echo "DAT-update is not working ! ---> Failed"
                fi
        else
                echo "/var/opt/ds_agent/patterns does not exist"
        fi
        sap_scanner_check
}

show_installation_details () {
        echo -e "\n# Show installation info:"
        OS_ID=$(grep "ID=" /etc/os-release | grep -v "_ID" | awk -F"=" '{print $2}' | sed 's/\"//g' | awk -F"_" '{print $1}')
        echo -e "\nPackage installed:"; $PMQA | grep "$DS_AGENT" || true
        echo -e "\nAgent Version:"; /opt/ds_agent/dsa_query -c GetPluginVersion 2>/dev/null | grep '.am:' | awk -F': ' '{print $2}' || true
        echo -e "\nshow status of ds_agent service:\n"; systemctl status ds_agent.service 2>/dev/null | cat || true
        echo -e "\nhost_GUID:"; /opt/ds_agent/sendCommand --get GetConfiguration 2>/dev/null | grep hostGUID | sed -e 's/ /\n/g' | grep hostGUID || true
        echo -e "\nAgent State:"; /opt/ds_agent/dsa_query -c GetAgentStatus 2>/dev/null | grep "AgentStatus.agentState:" || true
        echo -e "\nReal-Time:"; /opt/ds_agent/dsa_query -c "GetComponentInfo" "AM*" 2>/dev/null | grep mode || true
        echo -e "\nPolicy:"; /opt/ds_agent/sendCommand --get GetConfiguration 2>/dev/null | grep SecurityProfile | sed -e 's/ /\n/g' | egrep 'name|id' || true
        echo -e "\nSAP-VSI:"; /opt/ds_agent/sendCommand --get GetConfiguration 2>/dev/null | grep Feature | grep SAP || true
        echo ""
}

performance_test () {
        local is_stress="${1:-0}"
        echo -e "\n# Start OAS performance test:"
        date
        PERF_RES='0'
        cd "$AV_PATH"
        if [ "$PERF_RAN" -eq 1 ]; then
                mv "$PERF_LOG" "${PERF_LOG}_1"
        fi
        if bash "$PERF_TEST" >/dev/null 2>&1 & then
         echo "---> Performance Test started successfully"
         PERF_START="Performance Test started successfully ---> OK"
        else
         echo "---> Performance Test ---> Failed"
         PERF_START="Performance Test   ---> Failed"
         PERF_RES='1'
        fi
        sleep 120
        try='1'
        perf_run='1'
        while [ "$perf_run" -gt 0 ] && [ "$try" -le 30 ]; do
                echo '---> Perf-Test still running'
                perf_run=$(ps -ef | grep 'perf-OAS-test.sh' | grep -v grep | wc -l || true)
                sleep 60
                try=$((try + 1))
        done
        if [ "$perf_run" -gt 0 ]; then
                echo -e "\n---> Performance Test still running, but max time for perf-test has been reached\n"
                echo -e "\n---> CPU and RAM usage data can not be provided\n"
                PERF_RESULT="Perf Tests                 ---> FAILED"
                if [ "$is_stress" -eq 0 ]; then
                 record_result performance FAIL
                fi
                return 1
        else
                echo -e "\n---> Performance Test finished"
        fi
        echo -e "$(date)\n"
        PERF_RESULTS=$(tail -32 "$PERF_LOG")
        echo "$PERF_RESULTS"
        echo -e "\n---> see $PERF_LOG\n"
        CPU_U_BEF=$(grep 'CPU_USE_BEF=' "$PERF_LOG" | awk -F'=' '{print $2}')
        RAM_U_BEF=$(grep 'RAM_USE_BEF=' "$PERF_LOG" | awk -F'=' '{print $2}')
        CPU_U=$(grep 'CPU_USE=' "$PERF_LOG" | awk -F'=' '{print $2}')
        RAM_U=$(grep 'RAM_USE=' "$PERF_LOG" | awk -F'=' '{print $2}')
        CPU_U_MAX=$(grep 'CPU_USE_MAX=' "$PERF_LOG" | awk -F'=' '{print $2}')
        RAM_U_MAX=$(grep 'RAM_USE_MAX=' "$PERF_LOG" | awk -F'=' '{print $2}')
        CPU_U_AFT=$(grep 'CPU_USE_AFT=' "$PERF_LOG" | awk -F'=' '{print $2}')
        RAM_U_AFT=$(grep 'RAM_USE_AFT=' "$PERF_LOG" | awk -F'=' '{print $2}')
        echo "---> Max CPU usage while running OAS test is was ${CPU_U_MAX}%"
        echo "---> Max RAM usage while running OAS test is was ${RAM_U_MAX}%"
        CPU_U_DIFF_1=$(echo "$CPU_U - $CPU_U_BEF" | bc | awk '{printf "%.0f\n", $1}')
        RAM_U_DIFF_1=$(echo "$RAM_U - $RAM_U_BEF" | bc | awk '{printf "%.0f\n", $1}')
        if [ "$CPU_U_DIFF_1" -le "$CPU_U_LIMIT_1" ]; then
         if [ "$CPU_U_DIFF_1" = 0 ]; then
          echo "---> CPU usage while test is not higher than before the performance-test"
         else
          echo "---> CPU usage while test is only $CPU_U_DIFF_1 % higher than before the performance-test"
         fi
        else
         echo "---> CPU usage while test is more than $CPU_U_LIMIT_1 % higher than before performance-test"
         PERF_RES='1'
        fi
        if [ "$RAM_U_DIFF_1" -le "$RAM_U_LIMIT_1" ]; then
         if [ "$RAM_U_DIFF_1" = 0 ]; then
          echo "---> RAM usage while test is not higher than before the performance-test"
         else
          echo "---> RAM usage while test is only $RAM_U_DIFF_1 % higher than before the performance-test"
         fi
        else
         echo "---> RAM usage while test is more than $RAM_U_LIMIT_1 % higher than before performance-test"
         PERF_RES='1'
        fi
        CPU_U_DIFF_2=$(echo "$CPU_U_AFT - $CPU_U_BEF" | bc | awk '{printf "%.0f\n", $1}')
        RAM_U_DIFF_2=$(echo "$RAM_U_AFT - $RAM_U_BEF" | bc | awk '{printf "%.0f\n", $1}')
        if [ "$CPU_U_DIFF_2" -le "$CPU_U_LIMIT_2" ]; then
         if [ "$CPU_U_DIFF_2" = 0 ]; then
          echo "---> CPU usage after test is not higher than before the performance-test"
         else
          echo "---> CPU usage after test is only $CPU_U_DIFF_2 % higher than before the performance-test"
         fi
        else
         echo "---> The Difference of the CPU usage before and after the test is $CPU_U_DIFF_2 %"
         echo "---> and therefor hihger than the Limit set to $CPU_U_LIMIT_2 %"
         PERF_RES='1'
        fi
        if [ "$RAM_U_DIFF_2" -le "$RAM_U_LIMIT_2" ]; then
         if [ "$RAM_U_DIFF_2" = 0 ]; then
          echo "---> RAM usage after test is not higher than before the performance-test"
         else
          echo "---> RAM usage after test is only $RAM_U_DIFF_2 % higher than before the performance-test"
         fi
        else
         echo "---> The Difference of the RAM usage before and after the test is $RAM_U_DIFF_2 %"
         echo "---> and therefor hihger than the Limit set to $RAM_U_LIMIT_2 %"
         PERF_RES='1'
        fi
        if [ "$PERF_RES" = '1' ]; then
         PERF_RESULT="Perf Tests                ---> FAILED"
         if [ "$is_stress" -eq 0 ]; then
          record_result performance FAIL
         fi
        else
         PERF_RESULT="Perf Tests                ---> OK"
         if [ "$is_stress" -eq 0 ]; then
          record_result performance PASS
         fi
        fi
        PERF_RAN='1'
}

performance_test_stress () {
        sleep 300
        stress_system
        performance_test 1 || true
        PERF_STRESS_RESULT=$(echo "$PERF_RESULT" | sed 's/Perf Tests/under add. CPU\/RAM usage/g')
        if [ -f "$PERF_LOG" ]; then
         mv "$PERF_LOG" "/var/tmp/${HOST}-perf-test_stress.txt"
        fi
        end_stress
        if echo "$PERF_STRESS_RESULT" | grep -q FAILED; then
         record_result performance_stress FAIL
        else
         record_result performance_stress PASS
        fi
}

policy_change() {
        echo -e "\n# Test policy change:"
        PO_CH_RES='0'
        policy_check
        if [ "$PO_CURR_ID" = "$policy_id_test" ]; then
         echo "---> Current policy = Test-policy"
         echo "---> Test makes no sense"
         record_result policy_change FAIL
         return 1
        fi
        echo "Trigger policy change via dsa_control -m policyid:<policy-ID>"
        if ! /opt/ds_agent/dsa_control -m "policyid:$policy_id_test" 1>/dev/null; then
         echo "---> /opt/ds_agent/dsa_control -m command to set new Policy ---> Failed"
         PO_CHANGE="Policy was not changed      ---> FAILED"
         PO_CH_RES='1'
        else
         sleep 60
         PO_ID=$(/opt/ds_agent/sendCommand --get GetConfiguration | grep SecurityProfile | sed -e 's/ /\n/g' | egrep 'id' | awk -F"'" '{print $2}' || true)
         if [ -z "$PO_ID" ]; then
          echo "---> /opt/ds_agent/sendCommand --get GetConfiguration command was not able to determine ID of new Policy"
          echo "Policy was not changed      ---> Failed"
          PO_CHANGE="Policy was not changed     ---> FAILED"
          PO_CH_RES='1'
         else
          echo "---> new Policy ID = $PO_ID"
          if [ "$PO_ID" != "$policy_id_test" ]; then
           echo "---> /opt/ds_agent/dsa_control -m command was not able to set new policy"
           PO_CH_RES='1'
          else
           echo "Policy successfully changed ---> Ok"
           PO_CHANGE="Policy successfully changed ---> OK"
           PO_NAME=$(/opt/ds_agent/sendCommand --get GetConfiguration | grep SecurityProfile | sed -e 's/ /\n/g' | egrep 'name' | awk -F"'" '{print $2}' || true)
           echo "---> new Policy Name = $PO_NAME"
          fi
         fi
        fi
        if [ "$PO_CH_RES" != 0 ]; then
         PO_CHANGE_RESULT="Policy Change Test   ---> FAILED"
         record_result policy_change FAIL
        else
         PO_CHANGE_RESULT="Policy Change Test   ---> OK"
         record_result policy_change PASS
        fi
}

upgrade_test () {
        echo -e "\n# Agent upgrade test:"
        AG_UP='0'
        remove_agent
        if ! install_agent; then
         echo "---> Default baseline agent installation failed; installing test version directly to continue remaining tests"
         AG_UP='1'
         remove_agent
         bash "$RUN_BASE/$DEPL_SCRIPT_TEST" -v "$AG_VERSION"
         sleep 30
         show_installation_details
        else
         echo "Upgrade to test-version"
         UPGRADE_RC=0
         { AG_UP_F="$( { bash "$RUN_BASE/$DEPL_SCRIPT_TEST" -v "$AG_VERSION" || UPGRADE_RC=$?; } 2>&1 1>&3 3>&- )"; } 3>&1
         if [ "$UPGRADE_RC" -ne 0 ]; then
          if echo "$AG_UP_F" | grep "$AG_TEST_VERSION" | grep -q 'is already installed'; then
           echo "---> Agent version $AG_TEST_VERSION is already installed"
           echo "---> Agent upgrade Test ---> Not possible"
           AG_UP='2'
          else
           echo "Agent upgrade ---> Failed"
           AG_UP='1'
          fi
         else
          DEPL='1'
          sleep 10
          show_installed_versions
         fi
        fi
        if [ "$AG_UP" = '1' ]; then
         echo "---> Agent Upgrade ---> Failed"
         AG_UP_RESULT="Agent Upgrade Test       ---> FAILED"
         record_result upgrade FAIL
        else
         if [ "$AG_UP" = '2' ]; then
          echo "---> Agent Upgrade not possible"
          AG_UP_RESULT="Agent Upgrade Test      ---> NOT POSSIBLE"
         else
          AG_UP_RESULT="Agent Upgrade Test      ---> OK"
          echo "---> Agent Upgrade ---> ok"
         fi
         record_result upgrade PASS
        fi
}

reset_agent () {
        echo -e "\nReset agent"
        if [ "$DSM" = 'CLA' ]; then
         info_dsm_cla
        else
         /opt/ds_agent/dsa_control -r 1>/dev/null || true
        fi
}

activate_agent () {
        echo -e "\nActivate Agent"
        ACT='1'
        ds_agent_check
        if [ "$DS" = "0" ]; then
         if [ "$DSM" = 'CLA' ]; then
          if [ "$DEPL" = '1' ]; then
           /opt/ds_agent/dsa_control -a "$ACTIVATIONURL" --dsm-retry-interval 5 --max-dsm-retries 5 --debug 1 "policyid:$policy_id" "groupid:$group_id" || true
          else
           info_dsm_cla
          fi
         else
           if [ -n "$group_id" ]; then
            /opt/ds_agent/dsa_control -a "$ACTIVATIONURL" --dsm-retry-interval 2 --max-dsm-retries 2 --debug 1 "tenantID:$tenant_id" "token:$token" "policyid:$policy_id" "groupid:$group_id" || true
           else
            /opt/ds_agent/dsa_control -a "$ACTIVATIONURL" --dsm-retry-interval 2 --max-dsm-retries 2 --debug 1 "tenantID:$tenant_id" "token:$token" "policyid:$policy_id" || true
           fi
         fi
         for ((i=0; i<5; i++)); do
                check_dsa_registered
                if [ "$DS_REG" = '0' ]; then
                 echo "ds_agent is activated and registered"
                 ACT='0'
                 show_installation_details
                 break
                else
                 echo "ds_agent is not registered, yet"
                 ACT='1'
                fi
                sleep 5
         done
         if [ "$ACT" = '1' ]; then
          echo -e "\nTrigger DSM communication"
          /opt/ds_agent/dsa_control -m || true
          sleep 60
          check_dsa_registered
          if [ "$DS_REG" = '0' ]; then
           ACT='0'
           show_installation_details
          else
           echo "ds_agent is not registered, even after 85 s"
          fi
         fi
        else
         echo "ds_agent is not running"
        fi
}

check_dsa_registered () {
        DSA_QUERY='/opt/ds_agent/dsa_query'
        if [[ "x$("$DSA_QUERY" -c "GetAgentStatus" "AgentStatus.dsmUrl" 2>/dev/null | grep -v "couldn't connect" || true)" == "x" ]]; then
         echo "ds_agent registered"
         DS_REG='0'
        else
         echo "ds_agent not registered"
         DS_REG='1'
        fi
}

reset_and_activation_check () {
        echo -e "\nReset/Activation check:"
        reset_agent
        activate_agent
        ds_agent_check
        if [ "$DS" != 0 ]; then
         echo "---> Reset/Activation check      ---> Failed"
         RES_ACT_RES="Reset/Activation check    ---> FAILED"
         RES_ACT='1'
        else
         echo "---> Reset/Activation check      ---> Ok"
         RES_ACT_RES="Reset/Activation check    ---> OK"
         RES_ACT='0'
        fi
        if [ "$RES_ACT" != 0 ]; then
         record_result reset_activation FAIL
        else
         record_result reset_activation PASS
        fi
}

check_diskspace_usage () {
        echo -e "\n# Check diskspace usage for Agent installation:"
        DS_OPT=$(du -ksx "$AG_DIR" | awk '{print $1}')
        DS_VAR=$(du -ksx "$VAR_DIR" | awk '{print $1}')
}

install_test () {
        echo -e "\n# Test Agent installation:"
        IS='1'
        DS_US='0'
        remove_agent
        DS_OPT_1=$(du -ksx "$OPT_DIR" | awk '{print $1}')
        if [ -d "$VAR_OPT_DIR" ]; then
                DS_VAR_1=$(du -ksx "$VAR_OPT_DIR" | awk '{print $1}')
        else
                DS_VAR_1=$(du -ksx /var | awk '{print $1}')
        fi
        install_agent
        sleep 60
        ds_agent_check
        if [ "$DS" != 0 ]; then
         echo "---> Install_test ---> Failed"
         INS_RES='Installation Test     ---> FAILED'
         record_result installation FAIL
         record_result disk_usage FAIL
         exit 1
        else
         echo "---> Install test ---> Ok"
         INS_RES='Installation Test     ---> OK'
         record_result installation PASS
        fi
        DS_OPT_2=$(du -ksx "$AG_DIR" | awk '{print $1}')
        DS_VAR_2=$(du -ksx "$VAR_DIR" | awk '{print $1}')
        DS_OPT_DIFF=$((DS_OPT_2 - DS_OPT_1))
        DS_VAR_DIFF=$((DS_VAR_2 - DS_VAR_1))
        if [ "$DS_OPT_DIFF" -gt "$DS_OPT_LIMIT" ]; then
         echo "---> Diskusage in /opt to high"
         echo "---> Diskusage test /opt ---> Failed"
         DS_US='1'
        else
         echo "---> Diskusage of /opt ---> Ok"
        fi
        if [ "$DS_VAR_DIFF" -gt "$DS_VAR_LIMIT" ]; then
         echo "---> Diskusage in /var to high"
         echo "---> Diskusage test /var ---> Failed"
         DS_US='1'
        else
         echo "---> Diskusage of /var ---> Ok"
        fi
        if [ "$DS_US" != 0 ]; then
         DS_US_RES='Disk usage Test     ---> FAILED'
         record_result disk_usage FAIL
        else
         DS_US_RES='Disk usage Test     ---> OK'
         record_result disk_usage PASS
        fi
        IS='0'
}

enable_sap_scanner () {
        echo -e "\n# Enable SAP-scanner Check:"
        if [ "$OS" = "Ubuntu" ] || [ "$OS" = "Debian" ]; then
         echo "SAP-scanner not supported on this OS"
         SAP_ACT_R='SAP scanner activation    ---> Not Supported on this OS'
         record_result sap_scanner SKIP
         return
        fi
        echo "Trigger policy change to activate SAP scanner"
        try='1'
        while [ "$SAP" = 0 ] && [ "$try" -le 5 ]; do
                echo '---> SAP scanner not activated, currently'
                SAP='0'
                echo 'change policy'
                if ! /opt/ds_agent/dsa_control -m "policyid:$policy_id_sap" 1>/dev/null; then
                 echo "---> set new Policy ---> Failed"
                fi
                sleep 60
                echo 'check scanner status'
                sap_scanner_check
                if [ "$SAP" != 1 ]; then
                 echo '---> SAP scanner still not activated'
                else
                 echo '---> SAP scanner is activated'
                 SAP='1'
                fi
                try=$((try + 1))
        done
        if [ "$SAP" != 1 ]; then
         echo '---> SAP scanner activation ---> Failed'
         SAP_ACT_R='SAP scanner activation      ---> FAILED'
        else
         echo '---> SAP scanner activation ---> Ok'
         SAP_ACT_R='SAP scanner activation      ---> OK'
         sleep 300
         am_driver_offline_check
         echo ''
         if [ "$AM_DR" != 0 ]; then
          SAP_ACT_R='SAP scanner activation     ---> FAILED'
          SAP='0'
         else
          SAP_ACT_R='SAP scanner activation     ---> OK'
         fi
        fi
        if [ "$OS" = "Ubuntu" ] || [ "$OS" = "Debian" ]; then
         record_result sap_scanner SKIP
        elif [ "$SAP" != 1 ]; then
         record_result sap_scanner FAIL
        else
         record_result sap_scanner PASS
        fi
}

am_driver_offline_check () {
        echo "Check if AM-driver is offline"
        if ! /opt/ds_agent/dsa_query -c "GetComponentInfo" "AM*" 2>/dev/null | grep driverOffline | grep -q false; then
         echo "---> AM-driver is offline ---> Failed"
         AM_DR='1'
        else
         echo "---> AM-driver is online ---> Ok"
         AM_DR='0'
        fi
}

test_sum () {
        echo -e '\n###################### Test Sum ############################\n'
        echo "Versions:"
        echo "Agent:            $AGENT"
        echo "DAT:              $DAT_VERSION"
        echo "DAT-date: $DAT_DATE"
        echo ""
        echo ""
        echo 'Test-Results:'
        echo '-------------'
        echo ""
        echo -e "$INS_RES"
        echo ""
        echo -e "$DS_US_RES"
        echo ""
        echo -e "$AG_UP_RESULT"
        echo ""
        echo -e "$AGT_R"
        echo ""
        echo -e "$OAS_RESULT"
        echo ""
        echo -e "$ODS_RESULT"
        echo ""
        echo -e "$PERF_RESULT"
        echo ""
        echo -e " $PERF_STRESS_RESULT"
        echo ""
        echo -e "$PO_CHANGE_RESULT"
        echo ""
        echo -e "$SAP_ACT_R"
        echo ""
        echo -e "$RES_ACT_RES"
        echo ""
        echo ""
        echo "===>  please do not forget to do a reboot and start test again !!!"
        echo ""
}
#########################################################################

index
sysstat_check
check_user
check_system
show_installed_versions
prepare_source_DIR
install_test
upgrade_test
agent_restart_test
policy_set_for_tests
eicar_OAS_test || true
performance_test || true
performance_test_stress
prepare_for_ODS_test || true
run_ODS_test || true
policy_change || true
reset_and_activation_check
enable_sap_scanner
show_installation_details
show_installed_versions
test_sum

pkill -f "tail -f $LOG" || true
pkill -f perf-OAS-test.sh || true
pkill -f "dd if=/dev/zero" || true
pkill -f "sar.sar" || true

exit 0
