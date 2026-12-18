function restore = baladin_path()
% baladin_path - Add the case classes, rectangular OPF and serial solver.
%   Keep restore in the calling function. Its cleanup runs on return or
%   error, so the driver and model tests both leave the user's path intact.
alg = fileparts(mfilename('fullpath'));
src = fileparts(fileparts(alg));
app = fullfile(src, 'app');
opf = fullfile(app, 'create_OPF');
oldpath = path;
restore = onCleanup(@() path(oldpath));
addpath(app, opf, fullfile(opf,'rectangular'), alg, ...
    fullfile(alg,'aux_func'), fullfile(alg,'option'), '-begin');
