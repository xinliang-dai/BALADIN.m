function V = diag_sparse(v)
    % diag_sparse - Put one coefficient per row on a sparse diagonal.
    %   V = diag_sparse(v) supports row and column vectors. Supplying the
    %   matrix dimensions keeps zero coefficients in the index space,
    %   including unrated branches and buses with zero multiplier.
    n = numel(v);
    V = sparse(1:n,1:n,v,n,n);
end
