{ pkgs, lib, ... }:
{
  home.packages = with pkgs; [
    # git[hub]
    gh
    git-filter-repo
    git-lfs
    git-extras
    git-trim
    git-who
    gitflow
  ];

  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = true;

    extensions = [
      pkgs.gh-dash
      pkgs.gh-stack
    ];
  };

  home.file.".agents/plugins/marketplace.json".source = ./files/agents-plugins/marketplace.json;

  home.file.".local/share/codex/plugins/no-gpg-sign" = {
    source = ./files/agents-plugins/plugins/no-gpg-sign;
  };

  programs.git = {
    enable = true;

    settings = {
      user.name = lib.mkDefault "Zachery Hostens";
      alias = {
        co = "checkout";
        st = "status";
        ci = "commit";
        b = "branch -v -a";
        lb = "branch -v";
        mb = "merge-base";
        cp = "cherry-pick";
        l = "log --graph --decorate";
        merged = "trim --dry-run";
        ru = "remote update --prune";
        lg = "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr)%Creset' --abbrev-commit --date=relative";
      };

      # git settings
      commit.cleanup = "strip";
      fetch.prune = true;
      help.autocorrect = 2;
      init.defaultBranch = "main";
      log.date = "iso";
      merge.conflictstyle = "zdiff3";
      merge.log = true;
      pull.ff = "only";
      push.default = "current";
      rebase.autostash = true;
      rerere.enabled = true;

      # git-trim: find local branches whose upstream was merged (including
      # rebase and squash merges) or is gone, and offer to delete them.
      #   git merged  -> list candidates only (alias for `git trim --dry-run`)
      #   git trim    -> list candidates, then confirm before deleting
      trim = {
        bases = "main,master,develop";
        protected = "main,master,develop,release-*,hotfix/*";
        delete = "merged:origin,stray";
        confirm = true;
        detach = true;
      };

      core = {
        packedGitLimit = "1g";
        quotePath = false;
        whitespace = "space-before-tab,-indent-with-non-tab,trailing-space";
      };

      color = {
        branch = true;
        diff = true;
        editor = "nvim";
        status = true;
      };

      diff = {
        algorithm = "histogram";
        renames = "copies";

        age.textconv = "cat";
      };

      url = {
        "https://github.com/" = {
          insteadOf = "hub:";
          pushInsteadOf = "hub:";
        };

        "https://gitlab.com/" = {
          insteadOf = "lab:";
          pushInsteadOf = "lab:";
        };
      };

      lfs = {
        repositoryformatversion = 0;
      };

      filter = {
        "age" = {
          clean = "age -R .recipients -a -";
          smudge = "age -d -i \${AGE_IDENTITY_FILE} -";
          required = true;
        };
        "lfs" = {
          clean = "git-lfs clean -- %f";
          smudge = "git-lfs smudge -- %f";
          process = "git-lfs filter-process";
          required = true;
        };
      };
    };

    ignores = [
      "*~"
      "*.swp"
      "._*"
      "*.example"
      "*.sample"

      # Apple Specific
      ".DS_Store"
      ".AppleDouble"
      ".LSOverride"
      "Icon"
      ".Spotlight-V100"
      ".Trashes"
    ];
  };

  programs.gh-dash = {
    enable = true;
    settings = {
      prSections = [
        {
          title = "Mine";
          filters = "is:open author:@me";
        }
        {
          title = "Involved";
          filters = "is:open involves:@me -author:@me -author:app/renovate";
        }
      ];
    };
  };
}
