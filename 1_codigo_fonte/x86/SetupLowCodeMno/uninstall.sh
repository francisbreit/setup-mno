#!/usr/bin/bash
setupmno_t() { local k="$1"; shift || true; printf '%s' "$k"; }
for _i18n_lib in "/root/SetupLowCodeMno/i18n.sh" "$(dirname "${BASH_SOURCE[0]}")/i18n.sh"; do
    [ -f "$_i18n_lib" ] && [ ! -L "$_i18n_lib" ] && { source "$_i18n_lib"; break; }
done
exit_word=$(setupmno_t common.exit)

while true; do

clear


echo ""
echo ""
echo -e "\e[93m======================================================================\e[0m"
echo -e "\e[93m=              \e[33m$(setupmno_t uninstall.header_title)            =\e[0m"
echo -e "\e[93m=              \e[33m$(setupmno_t uninstall.header_sub)              =\e[0m"
echo -e "\e[93m=====≈================================================================\e[0m" 
setupmno_t uninstall.info1; echo ""
setupmno_t uninstall.info2; echo ""
echo ""

PS3="$(setupmno_t uninstall.ps3)"
names=$(docker stack ls --format "{{.Name}}") 
    select name in ${names} "${exit_word}"; do
if [ "$name" != "${exit_word}" ]; then
setupmno_t uninstall.warn "$name"; echo ""
  read -p "$(setupmno_t uninstall.confirm "$name")" confirma2
else
  cd /
  cd
  exit 0


fi
if [ "$confirma2" == "y" ] || [ "$confirma2" == "Y" ] || [ "$confirma2" == "s" ] || [ "$confirma2" == "S" ]; then

docker stack remove always $name.yaml $name &&  
break

else
    break
fi

    [[ $name == "${exit_word}" ]] && break
    done
done

