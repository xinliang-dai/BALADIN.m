function save_mpc(obj,fname)
    % save_mpc - Write the current network as a MATPOWER case.
    %
    %   obj.save_mpc(fname)
    %
    %   Use a .m or .mat filename supported by savecase. The exported
    %   matrices carry the current bus numbering. To export parent IDs
    %   from a regional case, call internal_to_external first.
    %
    % See also savecase, loadcase, MatPowerCasefile.internal_to_external.

    % Export a struct so the saved case can be read by MATPOWER without
    % constructing a MatPowerCasefile in the receiving session.
    mpc  = copy_object(obj);
    % copy_object omits empty fields. MATPOWER still requires both
    % matrices for a load-only region or a case with no branch rows.
    mpc.gen = obj.gen;
    mpc.branch = obj.branch;
    savecase(fname,mpc);
end
