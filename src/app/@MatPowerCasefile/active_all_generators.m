function obj = active_all_generators(obj)
    % active_all_generators - Put every generator in the case in service.
    %
    %   obj = obj.active_all_generators()
    %
    %   To include offline rows from a case file, construct the object
    %   from a struct before ext2int filters the case.
    %     obj = MatPowerCasefile(loadcase('case9'));
    %     obj = obj.active_all_generators();
    %
    % See also MatPowerCasefile.remove_offline_generators, idx_gen, ext2int.

    % Only the service flag changes. The existing dispatch in MW and MVAr,
    % generator limits, cost rows and bus types remain as supplied.
    [~, ~, ~, ~, ~, ~, ~, GEN_STATUS] = idx_gen;
    obj.gen(:,GEN_STATUS) = 1;
end
