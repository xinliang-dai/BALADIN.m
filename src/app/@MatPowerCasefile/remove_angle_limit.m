function obj = remove_angle_limit(obj)
    % remove_angle_limit - Disable branch voltage angle difference limits.
    %
    %   obj = obj.remove_angle_limit()
    %
    %   ANGMIN and ANGMAX bound VA(from) - VA(to) in degrees. This
    %   operation leaves bus angles and transformer phase shifts intact.
    %
    % See also MatPowerCasefile.remove_line_limit, idx_brch, makeAang.

    [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ANGMIN, ANGMAX] = idx_brch;
    % A full turn in either direction marks an unrestricted difference
    % for MATPOWER and the rectangular regional formulation.
    obj.branch(:,ANGMIN) = -360;
    obj.branch(:,ANGMAX) =  360;
end
