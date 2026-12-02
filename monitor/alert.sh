#!/bin/bash

N=$(sudo docker logs app 2>&1 | grep -c "suspecte")

if [ "$N" -gt 5 ]; then
    echo "ALERTE : $N requetes suspectes (> 5)"
    exit 1
else
    echo "OK : $N requetes suspectes"
fi
