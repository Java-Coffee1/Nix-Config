#!/bin/bash


BACKUPS_DIR=('/data/dir/1' '/data/dir/2')

for dir in "${BACKUPS_DIR[@]}"; do
  echo $dir
done 

