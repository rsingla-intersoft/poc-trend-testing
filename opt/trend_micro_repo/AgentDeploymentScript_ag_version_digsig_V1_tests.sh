#!/bin/bash

######################################################################################################
show_usage() {
        echo "Usage: $0 [option] {-h|-v}"
        echo " -h   show usage/help"
        echo " -v   Agent-Version e.g. 20.0.0.8137"
}

while getopts "h?v:" opt; do
    case "$opt" in
    h|\?)
        show_usage
        exit 10
        ;;
    v)
        if [[ ! "$OPTARG" =~ ^[0-9]{0,2}\.[0-9]\.[0-9]\.[0-9]{0,5}$ ]]; then
         show_usage
         exit 11
        fi
        AG_VERSION=$OPTARG
        echo "AG_VERSION: $AG_VERSION"
        ;;
    *)
        show_usage
        exit 12
    esac
done

if [ $OPTIND == 1 ]; then
    echo "show usage"
    show_usage
    exit 13
fi
######################################################################################################

ACTIVATIONURL='dsm://agents.workload.ca-1.cloudone.trendmicro.com:443/'
MANAGERURL='https://workload.ca-1.cloudone.trendmicro.com:443'
CURLOPTIONS='--silent --tlsv1.2'
linuxPlatform='';
isRPM='';

if [[ $(/usr/bin/id -u) -ne 0 ]]; then
    echo You are not running as the root user.  Please try again with root privileges.;
    logger -t You are not running as the root user.  Please try again with root privileges.;
    exit 1;
fi;

if ! type curl >/dev/null 2>&1; then
    echo "Please install CURL before running this script."
    logger -t Please install CURL before running this script
    exit 1
fi

# Detect Linux platform
platform='';  # platform for requesting package
runningPlatform='';   # platform of the running machine
majorVersion='';
platform_detect() {
 isRPM=1
 if !(type lsb_release &>/dev/null); then
    distribution=$(cat /etc/*-release | grep '^NAME' );
    release=$(cat /etc/*-release | grep '^VERSION_ID');
 else
    distribution=$(lsb_release -i | grep 'ID' | grep -v 'n/a');
    release=$(lsb_release -r | grep 'Release' | grep -v 'n/a');
 fi;
 if [ -z "$distribution" ]; then
    distribution=$(cat /etc/*-release);
    release=$(cat /etc/*-release);
 fi;

 releaseVersion=${release//[!0-9.]};
 case $distribution in
     *"Debian"*)
        platform='Debian_'; isRPM=0; runningPlatform=$platform;
        if [[ $releaseVersion =~ ^7.* ]]; then
           majorVersion='7';
        elif [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        elif [[ $releaseVersion =~ ^9.* ]]; then
           majorVersion='9';
        elif [[ $releaseVersion =~ ^10.* ]]; then
           majorVersion='10';
        elif [[ $releaseVersion =~ ^11.* ]]; then
           majorVersion='11';
        elif [[ $releaseVersion =~ ^12.* ]]; then
           majorVersion='12';
        fi;
        ;;

     *"Ubuntu"*)
        platform='Ubuntu_'; isRPM=0; runningPlatform=$platform;
        if [[ $releaseVersion =~ ([0-9]+)\.(.*) ]]; then
           majorVersion="${BASH_REMATCH[1]}.04";
        fi;
        ;;

     *"SUSE"* | *"SLES"*)
        platform='SuSE_'; runningPlatform=$platform;
        if [[ $releaseVersion =~ ^11.* ]]; then
           majorVersion='11';
        elif [[ $releaseVersion =~ ^12.* ]]; then
           majorVersion='12';
        elif [[ $releaseVersion =~ ^15.* ]]; then
           majorVersion='15';
        fi;
        ;;

     *"Oracle"* | *"EnterpriseEnterpriseServer"*)
        platform='Oracle_OL'; runningPlatform=$platform;
        if [[ $releaseVersion =~ ^5.* ]]; then
           majorVersion='5'
        elif [[ $releaseVersion =~ ^6.* ]]; then
           majorVersion='6';
        elif [[ $releaseVersion =~ ^7.* ]]; then
           majorVersion='7';
        elif [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        elif [[ $releaseVersion =~ ^9.* ]]; then
           majorVersion='9';
        fi;
        ;;

     *"CentOS"*)
        platform='RedHat_EL'; runningPlatform='CentOS_';
        if [[ $releaseVersion =~ ^5.* ]]; then
           majorVersion='5';
        elif [[ $releaseVersion =~ ^6.* ]]; then
           majorVersion='6';
        elif [[ $releaseVersion =~ ^7.* ]]; then
           majorVersion='7';
        elif [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        fi;
        ;;

     *"AlmaLinux"*)
        platform='RedHat_EL'; runningPlatform='AlmaLinux_';
        if [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        elif [[ $releaseVersion =~ ^9.* ]]; then
           majorVersion='9';
        fi;
        ;;

     *"Rocky"*)
        platform='RedHat_EL'; runningPlatform='Rocky_';
        if [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        elif [[ $releaseVersion =~ ^9.* ]]; then
           majorVersion='9';
        fi;
        ;;

     *"MIRACLE"*)
        platform='RedHat_EL'; runningPlatform='Miracle_';
        if [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        elif [[ $releaseVersion =~ ^9.* ]]; then
           majorVersion='9';
        fi;
        ;;

     *"CloudLinux"*)
        platform='CloudLinux_'; runningPlatform=$platform;
        if [[ $releaseVersion =~ ([0-9]+)\.(.*) ]]; then
           majorVersion="${BASH_REMATCH[1]}";
        fi;
        ;;

     *"Amazon"*)
        platform='amzn'; runningPlatform=$platform;
        if [[ $(uname -r) == *"amzn2023"* ]]; then
           majorVersion='2023';
        elif [[ $(uname -r) == *"amzn2"* ]]; then
           majorVersion='2';
        elif [[ $(uname -r) == *"amzn1"* ]]; then
           majorVersion='1';
        fi;
        ;;

     *"RedHat"* | *"Red Hat"*)
        platform='RedHat_EL'; runningPlatform=$platform;
        if [[ $releaseVersion =~ ^5.* ]]; then
           majorVersion='5';
        elif [[ $releaseVersion =~ ^6.* ]]; then
           majorVersion='6';
        elif [[ $releaseVersion =~ ^7.* ]]; then
           if [[ ${distribution} == *"Workstation"* ]]; then
              runningPlatform='RedHatWorkstation_';
           fi;
           majorVersion='7';
        elif [[ $releaseVersion =~ ^8.* ]]; then
           majorVersion='8';
        elif [[ $releaseVersion =~ ^9.* ]]; then
           majorVersion='9';
        fi;
        ;;

 esac

 if [[ -z "${platform}" ]] || [[ -z "${majorVersion}" ]]; then
    echo Unsupported platform is detected
    logger -t Unsupported platform is detected
    false
 else
    archType='i386'; architecture=$(arch);
    platforms32Bit=("RedHat_EL5", "RedHat_EL6", "Oracle_OL5", "Oracle_OL6", "SuSE_10", "SuSE_11", "CloudLinux_5")
    if [[ ${architecture} == *"x86_64"* ]]; then
       archType='x86_64';
    elif [[ ${architecture} == *"aarch64"* ]]; then
       archType='aarch64';
    elif [[ ${architecture} == *"ppc64le"* ]]; then
       archType='ppc64le';
    fi

    if [[ ${archType} == 'i386' ]] && [[ ! ${platforms32Bit[*]} =~ "${platform}${majorVersion}" ]]; then
       echo Unsupported architecture is detected
       logger -t Unsupported architecture is detected
       exit 1
    fi

    linuxPlatform="${platform}${majorVersion}/${archType}/";
 fi
}

platform_detect
if [[ -z "${linuxPlatform}" ]] || [[ -z "${isRPM}" ]]; then
    echo Unsupported platform is detected
    logger -t Unsupported platform is detected
    exit 1
fi

if [[ ${linuxPlatform} == *"SuSE_15"* ]]; then
    if ! type pidof &> /dev/null || ! type start_daemon &> /dev/null || ! type killproc &> /dev/null; then
        echo Please install sysvinit-tools before running this script
        logger -t Please install sysvinit-tools before running this script
        exit 1
    fi
fi

echo Downloading agent package...
if [[ $isRPM == 1 ]]; then package='agent.rpm'
    else package='agent.deb'
fi
#curl -H "Agent-Version-Control: on" -L $MANAGERURL/software/agent/${runningPlatform}${majorVersion}/${archType}/$package?tenantID=8446 -o /tmp/$package $CURLOPTIONS
curl -H "Agent-Version-Control: off" -L $MANAGERURL/software/agent/${runningPlatform}${majorVersion}/${archType}/$AG_VERSION/$package?tenantID=8446 -o /tmp/$package $CURLOPTIONS

#echo Installing agent package...
rc=1
if [[ $isRPM == 1 && -s /tmp/agent.rpm ]]; then
    rpm -q ds_agent 1>/dev/null
    if [  $? -ne 0 ]; then
        RPM_OPT='-ihv'
        echo Installing agent package...
    else
        RPM_OPT='-U'
        echo Upgrading agent package...
    fi
    output=$(rpm --checksig /tmp/agent.rpm)
    rc=$?
    if [[ ${rc} != 0 ]] || [[ ${output} != *"pgp"* &&  ${output} != *"signatures"* ]]; then
        echo The digital signature on the agent installer is invalid.
        exit 1
    fi
#    rpm -ihv /tmp/agent.rpm
	rpm $RPM_OPT /tmp/agent.rpm
    rc=$?
elif [[ -s /tmp/agent.deb ]]; then
    output=$(dpkg-sig --verify /tmp/agent.deb)
    rc=$?
    if [[ ${rc} != 0 ]] || [[ ${output} != *"GOODSIG"* ]] ; then
        echo The digital signature on the agent installer is invalid.
        exit 1
    fi
    dpkg -i /tmp/agent.deb
    rc=$?
else
    echo Failed to download the agent package. Please make sure the package is imported in the Workload Security Manager
    logger -t Failed to download the agent package. Please make sure the package is imported in the Workload Security Manager
    exit 1
fi
if [[ ${rc} != 0 ]]; then
    echo Failed to install the agent package
    logger -t Failed to install the agent package
    exit 1
fi

echo Install the agent package successfully

sleep 15
/opt/ds_agent/dsa_control -r
/opt/ds_agent/dsa_control -a $ACTIVATIONURL "tenantID:2C68146E-1F84-190A-73FA-703AF6092A1A" "token:9CE70A6F-AD17-D4E9-8272-9E78FBD50CC6" "policyid:4"
# /opt/ds_agent/dsa_control -a dsm://agents.workload.ca-1.cloudone.trendmicro.com:443/ "tenantID:2C68146E-1F84-190A-73FA-703AF6092A1A" "token:9CE70A6F-AD17-D4E9-8272-9E78FBD50CC6" "policyid:4"
