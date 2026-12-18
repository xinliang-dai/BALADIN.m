function xi = distribute_variables(obj,X,type)
    % distribute_variables - Undo stacking in the regional model order.
    %   The state, equality multipliers and inequality multipliers have
    %   different lengths, so each uses its own offsets from initialALADIN.
    if nargin < 3, type = 'full'; end
    switch type
        case 'full'
            entries = obj.entries_x;
        case 'eq'
            entries = obj.entries_eq;
        case 'iq'
            entries = obj.entries_iq;
        otherwise
            error('baladin:dimension','Expected full, eq or iq for the stacked vector.');
    end

    xi = cell(obj.Nregion,1);
    for j = 1:obj.Nregion
        xi{j} = X(entries{j});
    end
end
