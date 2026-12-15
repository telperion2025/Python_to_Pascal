import os, shutil, sys, tempfile
print(sys.version)
S = tempfile.gettempdir() + '\\fpc_shutil_probe'
if os.path.isdir(S):
    shutil.rmtree(S, ignore_errors=True)
os.makedirs(S + '/src/sub')
for rel, txt in [('src/a.txt', 'AAA'), ('src/sub/b.txt', 'BBB')]:
    with open(S + '/' + rel, 'w') as f:
        f.write(txt)
src_dir, src_file = S + '/src', S + '/src/a.txt'
def show(label, fn):
    try:
        r = fn()
        out = 'OK ' + repr(r)
    except BaseException as e:
        out = type(e).__name__ + ' | ' + str(e)
    print(label + ' :: ' + out.replace(S.replace('\\', '\\\\'), '<S2>').replace(S, '<S1>'))
print('S =', repr(S))
show('copyfile to dir', lambda: shutil.copyfile(src_file, S))
show('samefile', lambda: shutil.copyfile(src_file, src_file))
show('copyfile missing', lambda: shutil.copyfile(S + '/missing.txt', S + '/out.txt'))
show('copyfile dst missing dir', lambda: shutil.copyfile(src_file, S + '/no_dir/out.txt'))
shutil.copytree(src_dir, S + '/tree_copy')
show('copytree exists', lambda: shutil.copytree(src_dir, S + '/tree_copy'))
show('copytree not a dir', lambda: shutil.copytree(src_file, S + '/tree_from_file'))
show('rmtree file', lambda: shutil.rmtree(src_file))
show('rmtree missing', lambda: shutil.rmtree(S + '/no_such_dir'))
show('disk_usage missing', lambda: shutil.disk_usage(S + '/no_such_dir'))
show('which sh', lambda: shutil.which('sh'))
