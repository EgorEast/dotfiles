function y --wraps=yazi
    set tmpfile (mktemp -t yazi-cwd.XXXXXX)
    yazi --cwd-file=$tmpfile $argv
    set -l cwd (command cat -- $tmpfile)
    if test -n "$cwd" -a "$cwd" != "$PWD"
        cd $cwd
    end
    rm -f $tmpfile
end
