#!/bin/bash

RESULT_FILE=$1
OUTPUT_FILE=$2

cat <<EOF > ${OUTPUT_FILE}
<testsuite name="TrendMicroSuite">
EOF

while IFS=$'\t' read -r test result
do

if [ "$result" = "PASS" ]
then
cat <<EOF >> ${OUTPUT_FILE}
<testcase name="${test}" />
EOF

else
cat <<EOF >> ${OUTPUT_FILE}
<testcase name="${test}">
<failure>${test} failed</failure>
</testcase>
EOF

fi

done < ${RESULT_FILE}

echo "</testsuite>" >> ${OUTPUT_FILE}
