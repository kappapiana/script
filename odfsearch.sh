#!/bin/bash

[ "$1" ] || { echo "You forgot search string!" ; exit 1 ; }

find . -type f -name "*.od*" | while IFS= read -r i ; do
      unzip -ca "$i" 2>/dev/null | if grep -iq "$*" ; then
         
		       echo "string found in $i" | nl
	          fi
	  done
