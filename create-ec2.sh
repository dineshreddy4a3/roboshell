#!/bin/bash
instances=("mongodb" "redis" "mysql" "rabbitmq" "catalogue" "user" "cart" "shipping" "payment" "web")
domain_name="dine4a3.store"
hosted_zone_id="Z02864122O8DF5KQN5783"

for name in ${instances[@]}; do
    if [ $name == "shipping" ] || [ $name == "mysql" ]
    then
        instance_type="t3.medium"
    else
        instance_type="t3.micro"
    fi

    echo "creating instance for: $name with instance type: $instance_type"
    instance_id=$(aws ec2 run-instances \
        --image-id ami-0fdfb4d987b63ae72 \
        --instance-type $instance_type \
        --security-group-ids sg-0abde18215ee935cc \
        --subnet-id subnet-0e39c3a8c991be9e1 \
        --query 'Instances[0].InstanceId' \
        --output text)

    aws ec2 create-tags \
        --resources $instance_id \
        --tags Key=Name,Value=$name

    aws ec2 wait instance-running --instance-ids $instance_id

    if [ $name == "web" ]
    then
        public_ip=$(aws ec2 describe-instances \
            --instance-ids $instance_id \
            --query 'Reservations[0].Instances[0].PublicIpAddress' \
            --output text)
        ip_to_use=$public_ip
    else
        private_ip=$(aws ec2 describe-instances \
            --instance-ids $instance_id \
            --query 'Reservations[0].Instances[0].PrivateIpAddress' \
            --output text)
        ip_to_use=$private_ip
    fi

    echo "creating R53 record for $name with IP: $ip_to_use"
    aws route53 change-resource-record-sets \
        --hosted-zone-id $hosted_zone_id \
        --change-batch '{
            "Comment": "Creating a record set for '$name'",
            "Changes": [{
                "Action": "UPSERT",
                "ResourceRecordSet": {
                    "Name": "'$name.$domain_name'",
                    "Type": "A",
                    "TTL": 1,
                    "ResourceRecords": [{
                        "Value": "'$ip_to_use'"
                    }]
                }
            }]
        }'

done