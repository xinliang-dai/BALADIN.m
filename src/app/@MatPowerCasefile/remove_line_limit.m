function obj = remove_line_limit(obj)
    % remove_line_limit - Clear the MVA ratings on all branches.
    %
    %   obj = obj.remove_line_limit()
    %
    %   Clears the long-term, short-term and emergency ratings. Branch
    %   service flags, impedances and angle limits remain unchanged.
    %
    % See also MatPowerCasefile.remove_angle_limit, idx_brch.

    [~, ~, ~, ~, ~, RATE_A, RATE_B, RATE_C] = idx_brch;
    % Zero denotes an unlimited rating. The rectangular OPF omits both
    % terminal flow constraints for each branch with RATE_A equal to zero.
    obj.branch(:,[RATE_A,RATE_B,RATE_C]) = 0;
end
