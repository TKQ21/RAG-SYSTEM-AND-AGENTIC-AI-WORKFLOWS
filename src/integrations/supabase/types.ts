export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "17.1"
  }
  public: {
    Tables: {
      admin_emails: {
        Row: {
          created_at: string
          created_by: string | null
          email: string
          id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          created_by?: string | null
          email: string
          id?: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          email?: string
          id?: string
        }
        Relationships: []
      }
      chat_history: {
        Row: {
          company_id: string | null
          created_at: string | null
          document_id: string | null
          id: string
          message: string
          role: string
          session_id: string
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          company_id?: string | null
          created_at?: string | null
          document_id?: string | null
          id?: string
          message: string
          role: string
          session_id: string
          user_id?: string | null
        }
        Update: {
          company_id?: string | null
          created_at?: string | null
          document_id?: string | null
          id?: string
          message?: string
          role?: string
          session_id?: string
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "chat_history_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_history_document_id_fkey"
            columns: ["document_id"]
            isOneToOne: false
            referencedRelation: "documents"
            referencedColumns: ["id"]
          },
        ]
      }
      chat_sessions: {
        Row: {
          company_id: string
          created_at: string
          id: string
          session_id: string
          space_id: string | null
          title: string
          updated_at: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          company_id: string
          created_at?: string
          id?: string
          session_id: string
          space_id?: string | null
          title?: string
          updated_at?: string
          user_id: string
        }
        Update: {
          company_id?: string
          created_at?: string
          id?: string
          session_id?: string
          space_id?: string | null
          title?: string
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "chat_sessions_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_sessions_space_id_fkey"
            columns: ["space_id"]
            isOneToOne: false
            referencedRelation: "knowledge_spaces"
            referencedColumns: ["id"]
          },
        ]
      }
      companies: {
        Row: {
          admin_password_hash: string | null
          company_code: string
          company_name: string
          created_at: string
          email_domain: string | null
          id: string
          status: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          admin_password_hash?: string | null
          company_code: string
          company_name: string
          created_at?: string
          email_domain?: string | null
          id?: string
          status?: string
          updated_at?: string
        }
        Update: {
          admin_password_hash?: string | null
          company_code?: string
          company_name?: string
          created_at?: string
          email_domain?: string | null
          id?: string
          status?: string
          updated_at?: string
        }
        Relationships: []
      }
      document_chunks: {
        Row: {
          chunk_index: number
          company_id: string
          content: string
          created_at: string
          document_id: string
          document_name: string
          embedding: string | null
          end_char: number
          id: string
          page_num: number
          space_id: string | null
          start_char: number
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          chunk_index: number
          company_id: string
          content: string
          created_at?: string
          document_id: string
          document_name: string
          embedding?: string | null
          end_char?: number
          id?: string
          page_num?: number
          space_id?: string | null
          start_char?: number
          user_id?: string | null
        }
        Update: {
          chunk_index?: number
          company_id?: string
          content?: string
          created_at?: string
          document_id?: string
          document_name?: string
          embedding?: string | null
          end_char?: number
          id?: string
          page_num?: number
          space_id?: string | null
          start_char?: number
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "document_chunks_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "document_chunks_document_id_fkey"
            columns: ["document_id"]
            isOneToOne: false
            referencedRelation: "documents"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "document_chunks_space_id_fkey"
            columns: ["space_id"]
            isOneToOne: false
            referencedRelation: "knowledge_spaces"
            referencedColumns: ["id"]
          },
        ]
      }
      documents: {
        Row: {
          chunk_count: number
          company_id: string
          created_at: string
          id: string
          mime_type: string | null
          name: string
          size: number
          space_id: string | null
          status: string
          user_id: string | null
        }
        ComputedFields: never
        Insert: {
          chunk_count?: number
          company_id: string
          created_at?: string
          id?: string
          mime_type?: string | null
          name: string
          size?: number
          space_id?: string | null
          status?: string
          user_id?: string | null
        }
        Update: {
          chunk_count?: number
          company_id?: string
          created_at?: string
          id?: string
          mime_type?: string | null
          name?: string
          size?: number
          space_id?: string | null
          status?: string
          user_id?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "documents_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "documents_space_id_fkey"
            columns: ["space_id"]
            isOneToOne: false
            referencedRelation: "knowledge_spaces"
            referencedColumns: ["id"]
          },
        ]
      }
      knowledge_spaces: {
        Row: {
          company_id: string
          created_at: string
          description: string | null
          domain: string
          id: string
          is_private: boolean
          name: string
          owner_id: string
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          company_id: string
          created_at?: string
          description?: string | null
          domain?: string
          id?: string
          is_private?: boolean
          name: string
          owner_id: string
          updated_at?: string
        }
        Update: {
          company_id?: string
          created_at?: string
          description?: string | null
          domain?: string
          id?: string
          is_private?: boolean
          name?: string
          owner_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "knowledge_spaces_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
        ]
      }
      platform_settings: {
        Row: {
          created_at: string
          key: string
          updated_at: string
          value: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          key: string
          updated_at?: string
          value: string
        }
        Update: {
          created_at?: string
          key?: string
          updated_at?: string
          value?: string
        }
        Relationships: []
      }
      profiles: {
        Row: {
          company_id: string
          created_at: string
          email: string | null
          id: string
          name: string | null
          updated_at: string
        }
        ComputedFields: never
        Insert: {
          company_id: string
          created_at?: string
          email?: string | null
          id: string
          name?: string | null
          updated_at?: string
        }
        Update: {
          company_id?: string
          created_at?: string
          email?: string | null
          id?: string
          name?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "profiles_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
        ]
      }
      search_logs: {
        Row: {
          company_id: string
          created_at: string
          id: string
          latency_ms: number
          mode: string
          query: string
          results_count: number
          session_id: string | null
          space_id: string | null
          success: boolean
          user_id: string
        }
        ComputedFields: never
        Insert: {
          company_id: string
          created_at?: string
          id?: string
          latency_ms?: number
          mode?: string
          query: string
          results_count?: number
          session_id?: string | null
          space_id?: string | null
          success?: boolean
          user_id: string
        }
        Update: {
          company_id?: string
          created_at?: string
          id?: string
          latency_ms?: number
          mode?: string
          query?: string
          results_count?: number
          session_id?: string | null
          space_id?: string | null
          success?: boolean
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "search_logs_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "search_logs_space_id_fkey"
            columns: ["space_id"]
            isOneToOne: false
            referencedRelation: "knowledge_spaces"
            referencedColumns: ["id"]
          },
        ]
      }
      space_members: {
        Row: {
          access_level: string
          company_id: string
          created_at: string
          id: string
          space_id: string
          user_id: string
        }
        ComputedFields: never
        Insert: {
          access_level?: string
          company_id: string
          created_at?: string
          id?: string
          space_id: string
          user_id: string
        }
        Update: {
          access_level?: string
          company_id?: string
          created_at?: string
          id?: string
          space_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "space_members_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "space_members_space_id_fkey"
            columns: ["space_id"]
            isOneToOne: false
            referencedRelation: "knowledge_spaces"
            referencedColumns: ["id"]
          },
        ]
      }
      user_roles: {
        Row: {
          created_at: string
          id: string
          role: Database["public"]["Enums"]["app_role"]
          user_id: string
        }
        ComputedFields: never
        Insert: {
          created_at?: string
          id?: string
          role?: Database["public"]["Enums"]["app_role"]
          user_id: string
        }
        Update: {
          created_at?: string
          id?: string
          role?: Database["public"]["Enums"]["app_role"]
          user_id?: string
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      admin_add_admin_email: { Args: { _email: string }; Returns: undefined }
      admin_all_spaces: {
        Args: Record<PropertyKey, never>
        Returns: {
          chunk_count: number
          created_at: string
          description: string
          doc_count: number
          domain: string
          id: string
          is_private: boolean
          name: string
          owner_id: string
        }[]
      }
      admin_list_admin_emails: {
        Args: Record<PropertyKey, never>
        Returns: {
          created_at: string
          email: string
          has_account: boolean
        }[]
      }
      admin_recent_documents: {
        Args: { _limit?: number }
        Returns: {
          chunk_count: number
          created_at: string
          email: string
          id: string
          name: string
          size: number
          status: string
        }[]
      }
      admin_recent_queries: {
        Args: { _limit?: number }
        Returns: {
          created_at: string
          email: string
          id: string
          latency_ms: number
          mode: string
          query: string
          results_count: number
          success: boolean
        }[]
      }
      admin_remove_admin_email: { Args: { _email: string }; Returns: undefined }
      admin_user_overview: {
        Args: Record<PropertyKey, never>
        Returns: {
          chunk_count: number
          doc_count: number
          email: string
          last_active: string
          query_count: number
          user_id: string
        }[]
      }
      can_read_space: {
        Args: { _space_id: string; _user_id: string }
        Returns: boolean
      }
      can_write_space: {
        Args: { _space_id: string; _user_id: string }
        Returns: boolean
      }
      control_room_check_service: {
        Args: { _password: string }
        Returns: boolean
      }
      control_room_set_password: {
        Args: { _password: string }
        Returns: undefined
      }
      control_room_unlock: { Args: { _password: string }; Returns: boolean }
      current_company_id: { Args: Record<PropertyKey, never>; Returns: string }
      delete_document: { Args: { _document_id: string }; Returns: boolean }
      has_role: {
        Args: {
          _role: Database["public"]["Enums"]["app_role"]
          _user_id: string
        }
        Returns: boolean
      }
      is_company_admin: { Args: Record<PropertyKey, never>; Returns: boolean }
      is_space_owner: {
        Args: { _space_id: string; _user_id: string }
        Returns: boolean
      }
      is_super_admin: { Args: Record<PropertyKey, never>; Returns: boolean }
      join_company_with_code: { Args: { _code: string }; Returns: Json }
      match_document_chunks: {
        Args: {
          filter_company_id?: string
          filter_space_id?: string
          filter_user_id: string
          match_count?: number
          match_threshold?: number
          query_embedding: string
        }
        Returns: {
          chunk_index: number
          content: string
          document_id: string
          document_name: string
          end_char: number
          id: string
          page_num: number
          similarity: number
          start_char: number
        }[]
      }
      my_company: { Args: Record<PropertyKey, never>; Returns: Json }
      my_company_has_admin_password: {
        Args: Record<PropertyKey, never>
        Returns: boolean
      }
      provision_my_profile: { Args: Record<PropertyKey, never>; Returns: Json }
      same_company: { Args: { _user_id: string }; Returns: boolean }
      set_user_role: {
        Args: { _enabled: boolean; _role: string; _user_id: string }
        Returns: undefined
      }
      space_access_level: {
        Args: { _space_id: string; _user_id: string }
        Returns: string
      }
      super_admin_all_users: {
        Args: Record<PropertyKey, never>
        Returns: {
          company_id: string
          company_name: string
          created_at: string
          email: string
          roles: string[]
          user_id: string
        }[]
      }
      super_admin_companies: {
        Args: Record<PropertyKey, never>
        Returns: {
          chunk_count: number
          company_code: string
          company_name: string
          created_at: string
          doc_count: number
          id: string
          query_count: number
          status: string
          user_count: number
        }[]
      }
      super_admin_company_activity: {
        Args: { _company_id: string; _limit?: number }
        Returns: Json
      }
      super_admin_company_users: {
        Args: { _company_id: string }
        Returns: {
          created_at: string
          email: string
          name: string
          roles: string[]
          user_id: string
        }[]
      }
      super_admin_create_company: {
        Args: { _code: string; _domain?: string; _name: string }
        Returns: string
      }
      super_admin_create_company_full: {
        Args: {
          _code: string
          _domain: string
          _name: string
          _password: string
        }
        Returns: string
      }
      super_admin_set_company_domain: {
        Args: { _company_id: string; _domain: string }
        Returns: undefined
      }
      super_admin_set_company_password: {
        Args: { _company_id: string; _password: string }
        Returns: undefined
      }
      super_admin_set_company_status: {
        Args: { _company_id: string; _status: string }
        Returns: undefined
      }
      super_admin_set_role: {
        Args: { _enabled: boolean; _role: string; _user_id: string }
        Returns: undefined
      }
      super_admin_set_user_company: {
        Args: { _company_id: string; _user_id: string }
        Returns: undefined
      }
      sync_my_admin_role: { Args: Record<PropertyKey, never>; Returns: boolean }
      verify_company_admin_password: {
        Args: { _company_name: string; _password: string }
        Returns: boolean
      }
      verify_company_code: { Args: { _code: string }; Returns: boolean }
    }
    Enums: {
      app_role:
        | "admin"
        | "moderator"
        | "user"
        | "super_admin"
        | "company_admin"
        | "company_user"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  public: {
    Enums: {
      app_role: [
        "admin",
        "moderator",
        "user",
        "super_admin",
        "company_admin",
        "company_user",
      ],
    },
  },
} as const
