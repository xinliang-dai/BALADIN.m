function save_local_mpc(obj,fname,region)
    % save_local_mpc - Export one region in MATPOWER case format.
    %
    %   net.save_local_mpc(fname) exports region 2, as in the original examples.
    %   net.save_local_mpc(fname, region) selects a region by its area number.
    %
    %   Call split_mpc first. Use a .mat filename for a MAT-file or .m
    %   for a MATLAB case function. Core buses precede neighboring copies.
    %   Local cases contain only the generators owned by the region and
    %   may lack a reference bus for a stand-alone power flow.
    %
    % See also splitMPC.split_mpc, MatPowerCasefile.save_mpc, savecase.

    narginchk(2,3);
    fname = convertStringsToChars(fname);
    validateattributes(fname,{'char'},{'row','nonempty'},'save_local_mpc','fname');
    if isempty(obj.mpc_local)
        error('baladin:region','Call split_mpc before exporting a region.');
    end
    if nargin < 3
        region = 2;
    end
    validateattributes(region,{'numeric'}, ...
        {'scalar','integer','positive','<=',numel(obj.mpc_local)}, ...
        'save_local_mpc','region');

    % Keep the local numbering used by the equations. Each local row j
    % refers to parent bus obj.mpc_local(region).i2e(j).
    obj.mpc_local(region).save_mpc(fname);
end
