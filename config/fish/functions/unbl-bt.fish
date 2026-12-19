function unbl-bt --wraps='sudo rfkill unblock bluetooth' --description 'alias unbl-bt=sudo rfkill unblock bluetooth'
    sudo rfkill unblock bluetooth $argv
end
