function restore = setup_baladin()
% setup_baladin - Add the BALADIN.m interface to the MATLAB path.
%
%   From the project root, run
%     setup_baladin
%     [results, flag] = run_distopf('case9', 2);
%
%   The test suite requests a cleanup object to restore the caller's path.
%   A call without an output keeps the interface available for this session.
%
% See also run_distopf, baladin_options, test_distopf.

root = fileparts(mfilename('fullpath'));
src = fullfile(root,'src');
app = fullfile(src,'app');
opf = fullfile(app,'create_OPF');
solver = fullfile(src,'solver','BALADIN');
if nargout
    previous = path;
    restore = onCleanup(@() path(previous));
end
% Match the folder order in baladin_path so repeated solves keep the same path.
addpath(app, opf, fullfile(opf,'rectangular'), solver, ...
    fullfile(solver,'aux_func'), fullfile(solver,'option'), ...
    root, fullfile(src,'example'), fullfile(src,'test'), '-begin');
end
