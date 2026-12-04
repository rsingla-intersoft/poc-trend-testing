#!/bin/bash
#set -x
# performance testing for TrendMicro ds_agent
# 03.08.2023	included RAM checks
# 04.08.2023	changed sar logging
# 15.11.2023	adjusted CPU and RAM max usage for debian OS
# 23.11.2023	incl. file-creation and reading 
# 23.11.2023	reduced test-loops from 3 to 2 
# 01.12.2023	adjusted CPU and RAM max usage for fedora OS and esp. for RHEL7
 
index () {
 HOST=`hostname`
 SOURCE_PATH=`dirname $0`
 AV_PATH=`cd $SOURCE_PATH && pwd`
 LOG_DIR="/var/tmp"
 LOG="$LOG_DIR/$HOST-perf-test.txt"
 TEE=`which tee`
 CMD_TEE="$TEE -a"
 SOURCE_PATH=`dirname $0`
 SAR="/var/tmp/sar.sar"
 mv "$SAR" "$SAR"_1
 CONT="Perf-test-Cont-DIR"
 TEST_DIR="/Perf-test-DIR"
 mkdir -p $TEST_DIR

 # time after starting SAR and before starting the test in s
 PS_SLEEP='30'
 # time after ending the test 
 PAE_SLEEP='60'
 # time to get data after the test
 PA_SLEEP='30'

 # define check-parameter for sar-output for diff. OS
 RHEL_V=`grep VERSION_ID /etc/os-release | awk -F'\"' '{print $2}' | cut -b1-1`
 egrep 'ID_LIKE=debian|ID_LIKE="fedora"' /etc/os-release 1>/dev/null
 if [ "$?" -eq "0" ]; then
         CPU_F='4'
         MEM_F='6'
         MEM_FA='5'
         if [ "$RHEL_V" -eq "7" ]; then
                 MEM_F='5'
                 MEM_FA='4'
         fi
 else
         CPU_F='3'
         MEM_F='5'
         MEM_FA='5'
 fi

}

#while [ $counter -eq 1]; do top -H -b -n 1 | head -15 >>$LOG ; sleep 1; done

create_files () {
	mkdir /tmp/create_files_dir >/dev/null 2>&1
	filecount=0
	while [ $filecount -lt 10000 ] ; do
    	filesize=$(awk -v min=0 -v max=10000 'BEGIN{srand(); printf("%.2d", int(min+rand()*(max-min+1)))}')
    	filesize=$(($filesize+1024))
		EXT="$RANDOM"
    	base64 /dev/urandom |
    	head -c "$filesize" > /tmp/create_files_dir/file${filecount}.$EXT && cat /tmp/create_files_dir/file${filecount}.$EXT 1>/dev/null &
    	((filecount++))
	done
}

clean_files () {
	rm -rf /tmp/create_files_dir 1>/dev/null
}

run_performance_test () {
 echo -e 'start SAR log-processes:'
 clean_files
 sar -o $SAR 1 1>/dev/null &
 DATE_B=`date +%H:%M:%S`
 echo -e "Start SAR:	$DATE_B" | $CMD_TEE $LOG
 sleep $PS_SLEEP
 DATE_S=`date +%H:%M:%S`
 echo -e "Start Test Date:	$DATE_S" | $CMD_TEE $LOG
 counter=0
 loops=2
 while [ $counter -le $loops ]
 do
  cd /tmp
  create_files
  cp -pr $AV_PATH/$CONT $TEST_DIR 1>/dev/null
  top -H -b -n 1 | head -15 >>$LOG
  mkdir $TEST_DIR/1 1>/dev/null 1>/dev/null
  cp -pr $AV_PATH/$CONT $TEST_DIR/1 1>/dev/null
  top -H -b -n 1 | head -15 >>$LOG
  mkdir $TEST_DIR/2 1>/dev/null 1>/dev/null
  cp -pr $AV_PATH/$CONT $TEST_DIR/2 1>/dev/null
  top -H -b -n 1 | head -15 >>$LOG
  cp -pr $TEST_DIR "$TEST_DIR"_2 1>/dev/null
  cp -pr "$TEST_DIR"_2 $TEST_DIR/1 1>/dev/null
  top -H -b -n 1 | head -15 >>$LOG
  cp -pr "$TEST_DIR"_2 $TEST_DIR/2 1>/dev/null
  top -H -b -n 1 | head -15 >>$LOG
  cd $TEST_DIR 1>/dev/null
  rm -rf $CONT 1 2 1>/dev/null
  rm -rf "$TEST_DIR"_2 1>/dev/null
  top -H -b -n 1 | head -15 >>$LOG
  clean_files
  echo $counter
  (( counter++ ))
 done
 DATE_E=`date +%H:%M:%S`
 echo -e "End Test Date:	$DATE_E" | $CMD_TEE $LOG
 sleep $PAE_SLEEP
 echo -e "After further $PAE_SLEEP s:" >>$LOG
 top -H -b -n 1 | head -15 >>$LOG
 DATE_AE=`date +%H:%M:%S`
 echo -e "After Date:	$DATE_AE" | $CMD_TEE $LOG
 sleep $PA_SLEEP
 DATE_A=`date +%H:%M:%S`
 echo -e "After further $PA_SLEEP s:" >>$LOG
 echo -e "\nstop/kill SAR log-processes:"
 ps -ef | grep $SAR | grep -v grep | awk '{print $2}' | xargs -t kill 1>/dev/null
}

check_cpu_usage () {
 echo -e "Start Date:   $DATE_S" | $CMD_TEE $LOG
 echo -e "End Date:     $DATE_E" | $CMD_TEE $LOG
 echo -e "After Date:   $DATE_A\n" | $CMD_TEE $LOG
 CPU_USE_BEF=`sar -u -f $SAR -s $DATE_B -e $DATE_S 2>/dev/null | grep Average | awk '{print $3}'`
 echo -e "CPU_USE_BEF="$CPU_USE_BEF"" | $CMD_TEE $LOG
 CPU_USE=`sar -u -f $SAR -s $DATE_S -e $DATE_E 2>/dev/null | grep Average | awk '{print $3}'`
 CPU_USE_MAX=`sar -u -f $SAR -s $DATE_S -e $DATE_E 2>/dev/null | grep -v user | grep -v Aver | sed '1,2d' | awk -v cpu_f="$CPU_F" '{print $cpu_f}' | sort -n | tail -1`
 echo -e "CPU_USE_MAX="$CPU_USE_MAX"" | $CMD_TEE $LOG
 echo -e "CPU_USE="$CPU_USE"" | $CMD_TEE $LOG
 CPU_USE_AFT=`sar -u -f $SAR -s $DATE_AE -e $DATE_A 2>/dev/null | grep Average | awk '{print $3}'`
 echo -e "CPU_USE_AFT="$CPU_USE_AFT"\n" | $CMD_TEE $LOG
 echo -e "\n---> average CPU-usage before test = $CPU_USE_BEF%" | $CMD_TEE $LOG
 echo -e "\n---> average CPU-usage while test = $CPU_USE%" | $CMD_TEE $LOG
 echo -e "\n---> average CPU-usage after test = $CPU_USE_AFT%" | $CMD_TEE $LOG
 echo -e "\n---> max CPU-usage while test = $CPU_USE_MAX%" | $CMD_TEE $LOG
}

check_ram_usage () {
 RAM_USE_BEF=`sar -r -f $SAR -s $DATE_B -e $DATE_S 2>/dev/null | grep Average |   awk -v mem_f="$MEM_FA" '{print $mem_f}'`
 echo -e "\nRAM_USE_BEF="$RAM_USE_BEF"" | $CMD_TEE $LOG
 RAM_USE=`sar -r -f $SAR -s $DATE_S -e $DATE_E 2>/dev/null | grep Average |  awk -v mem_f="$MEM_FA" '{print $mem_f}'`
 echo -e "RAM_USE="$RAM_USE"" | $CMD_TEE $LOG
 RAM_USE_MAX=`sar -r -f $SAR -s $DATE_S -e $DATE_E 2>/dev/null | grep -v kbmemfree | grep -v Aver | awk -v mem_f="$MEM_F" '{print $mem_f}' | sort -n | tail -1`
 echo -e "RAM_USE_MAX="$RAM_USE_MAX"" | $CMD_TEE $LOG
 RAM_USE_AFT=`sar -r -f $SAR -s $DATE_AE -e $DATE_A 2>/dev/null | grep Average |  awk -v mem_f="$MEM_FA" '{print $mem_f}'`
 echo -e "RAM_USE_AFT="$RAM_USE_AFT"" | $CMD_TEE $LOG
 echo -e "\n---> average RAM-usage before test = $RAM_USE_BEF%" | $CMD_TEE $LOG
 echo -e "\n---> average RAM-usage while test = $RAM_USE%" | $CMD_TEE $LOG
 echo -e "\n---> average RAM-usage after test = $RAM_USE_AFT%" | $CMD_TEE $LOG
 echo -e "\n---> max RAM-usage while test = $RAM_USE_MAX%" | $CMD_TEE $LOG
}

datediff() {
 D1=$(date -d "$1" +%s)
 D2=$(date -d "$2" +%s)
# echo $(( (d1 - d2) / 86400 )) days
 echo $(( D1 - D2 ))
}

test_time () {
 TEST_TIME=`datediff "$DATE_E" "$DATE_S"`
 echo -e "\nTest was running for $TEST_TIME s" | $CMD_TEE $LOG
}

index
run_performance_test
check_cpu_usage
check_ram_usage
test_time

exit 0
